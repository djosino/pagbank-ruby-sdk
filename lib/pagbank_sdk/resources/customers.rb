# frozen_string_literal: true

require 'pagbank_sdk/errors'
require 'pagbank_sdk/records/customer'
require 'pagbank_sdk/resources/base'
require 'pagbank_sdk/search_result'

module PagBankSDK
  module Resources
    # Payloads go as given, with the API names, or not at all: a `security_code` that
    # is not a String of 3 or 4 digits is refused, never converted. The documentation
    # types it as integer, which would drop leading zeros (P-2).
    # TODO: validate the String in the sandbox before 0.1.0 (docs/DEBITOS.md).
    # [ASSUMPTION https://developer.pagbank.com.br/reference/criar-assinante] P-19:
    # `security_code` goes along with `encrypted`, though the page also says that no
    # other parameter should be sent with it.
    # TODO: validate the pair in the sandbox before 0.1.0 (docs/DEBITOS.md).
    class Customers < Base
      SECURITY_CODE = /\A[0-9]{3,4}\z/
      SECURITY_CODE_NAMES = [:security_code, 'security_code'].freeze
      REFERENCE_ID_LENGTH = 65
      TERM_ENCODINGS = [Encoding::UTF_8, Encoding::US_ASCII].freeze

      # https://developer.pagbank.com.br/reference/criar-assinante
      def create(payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        check_security_codes(payload[:billing_info])
        check_security_codes(payload['billing_info'])
        key = resolve_key(idempotency, idempotency_key)
        Customer.new(@client.request(
          service: 'customers.create', method: 'POST', endpoint: '/customers',
          payload:, idempotency_key: key, expect: 'id', context:,
          check: ->(sent) { check_security_codes(sent['billing_info']) }
        ))
      end

      # Replaces the card. Any 2xx is a success, so the Customer may come back empty.
      # [ASSUMPTION https://developer.pagbank.com.br/reference/alterar-dados-de-pagamento-do-assinante]
      # P-7: the body is the array itself; the schema shows it under `RAW_BODY`.
      # TODO: validate in the sandbox before 0.1.0 (docs/DEBITOS.md).
      def update_billing_info(id, items, idempotency: nil, idempotency_key: nil,
        context: {})
        check_payload(items, Array)
        check_security_codes(items)
        key = resolve_key(idempotency, idempotency_key)
        Customer.new(@client.request(
          service: 'customers.update_billing_info', method: 'PUT',
          endpoint: '/customers/{id}/billing_info', params: { id: },
          payload: items, idempotency_key: key, expect: :any, context:,
          check: method(:check_security_codes)
        ))
      end

      # Every subscriber, page by page. Raises where the listing cannot be completed,
      # after having yielded the previous pages. Without a block, an Enumerator.
      # https://developer.pagbank.com.br/reference/listar-assinantes
      def each(context: {}, &block)
        listing = list('customers.each', context)
        block ? listing.each(&block) : listing
      end

      # The whole listing, or an error; never a part of it.
      def all(context: {})
        list('customers.all', context).to_a
      end

      # One page of subscribers matching a document, name or e-mail. It does not prove
      # absence: scan `all` before creating one. The gem does not compare `tax_id`.
      # `q` goes as a header, as documented:
      # https://developer.pagbank.com.br/reference/listar-assinantes
      # [ASSUMPTION https://developer.pagbank.com.br/reference/listar-assinantes]
      # P-18: non-ASCII header and `q` with `offset`/`limit`.
      # TODO: validate in the sandbox before 0.1.0 (docs/DEBITOS.md).
      def search(term, offset: nil, limit: nil, context: {})
        check_term(term)
        check_page(offset, limit)
        search_page('customers.search', context,
          query: { offset:, limit: }, headers: { q: term })
      end

      # One page of subscribers with the application's own identifier (not the
      # subscriber `id`), up to 65 characters. Same limits as `search`.
      # https://developer.pagbank.com.br/reference/listar-assinantes
      # [ASSUMPTION https://developer.pagbank.com.br/reference/listar-assinantes]
      # P-6: not tried; if ignored, other subscribers come back.
      # TODO: validate in the sandbox before 0.1.0 (docs/DEBITOS.md).
      def search_by_reference_id(reference_id, offset: nil, limit: nil, context: {})
        check_reference_id(reference_id)
        check_page(offset, limit)
        search_page('customers.search_by_reference_id', context,
          query: { reference_id:, offset:, limit: })
      end

      private

      def list(service, context)
        paginate('customers', Customer, service:, endpoint: '/customers', context:)
      end

      def search_page(service, context, **request)
        search_result(@client.request(
          service:, method: 'GET', endpoint: '/customers', context:, **request,
        ))
      end

      # The term is personal data: it is never put in the error. An empty one could
      # match everybody, and a line break cannot go in a header.
      def check_term(term)
        return if searchable?(term)

        raise ArgumentError, 'term must be a non-blank, single-line UTF-8 String'
      end

      def check_reference_id(value)
        return if searchable?(value) && value.length <= REFERENCE_ID_LENGTH

        raise ArgumentError,
          'reference_id must be a non-blank, single-line String of up to 65 characters'
      end

      def searchable?(term)
        term.is_a?(String) && TERM_ENCODINGS.include?(term.encoding) &&
          term.valid_encoding? && !term.strip.empty? && !term.match?(/[[:cntrl:]]/)
      end

      def check_page(offset, limit)
        raise ArgumentError, 'offset must be a page number, from 0' unless
          offset.nil? || (offset.is_a?(Integer) && !offset.negative?)
        raise ArgumentError, 'limit must be a positive Integer' unless
          limit.nil? || (limit.is_a?(Integer) && limit.positive?)
      end

      # An unexpected body is an error, so that it never reads as "no results".
      def search_result(body)
        items = body['customers'] if body.is_a?(Hash)
        unless items.is_a?(Array) && items.all? { |item| Pagination.id?(item) }
          raise InvalidResponse, 'PagBank unreadable response (no customers)'
        end

        result_set = body['result_set']
        total = result_set['total'] if result_set.is_a?(Hash)
        SearchResult.new(
          items: items.map { |item| Customer.new(item) },
          total: total.is_a?(Integer) ? total : nil,
        )
      end

      # Runs on the payload as given and again as sent: an object with its own
      # `to_json` only shows its fields once serialized. A lone Hash is checked too.
      # The value is never put in the error.
      def check_security_codes(items)
        list = items.is_a?(Array) ? items : [items]
        cards = list.grep(Hash).flat_map { |item| item.values_at(:card, 'card') }
        cards.grep(Hash).each do |card|
          SECURITY_CODE_NAMES.each do |name|
            next unless card.key?(name)

            code = card[name]
            next if code.is_a?(String) && code.b.match?(SECURITY_CODE)

            raise InvalidInput, 'security_code must be a String of 3 or 4 digits'
          end
        end
      end
    end
  end
end
