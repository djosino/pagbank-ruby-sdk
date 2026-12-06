# frozen_string_literal: true

require 'pagbank_sdk/errors'
require 'pagbank_sdk/records/customer'
require 'pagbank_sdk/resources/base'
require 'pagbank_sdk/search_result'

module PagBankSDK
  module Resources
    # Payloads go as given, with the API names, or not at all: a `security_code` that
    # is not a String of 3 or 4 digits is refused, never converted. The documentation
    # types it as integer, which would drop leading zeros. The sandbox accepted the
    # String, together with `encrypted`, though the page says that no other parameter
    # should go with it (2026-12-06).
    class Customers < Base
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
      # https://developer.pagbank.com.br/reference/alterar-dados-de-pagamento-do-assinante
      # The body is the array itself, as the sandbox accepted (200 with the customer).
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
      # Observed in the sandbox: `q` matches part of a name, ignores case and combines
      # with `offset`/`limit`.
      # D-10: a term with an accent finds nothing, though the unaccented one finds the
      # accented name, so the accents are removed before sending. Both forms are erased
      # from the hook and the errors.
      def search(term, offset: nil, limit: nil, context: {})
        check_term(term)
        check_page(offset, limit)
        sent = without_accents(term)
        check_term(sent)
        search_page('customers.search', context,
          query: { offset:, limit: }, headers: { q: sent }, terms: [term])
      end

      # One page of subscribers with the application's own identifier (not the
      # subscriber `id`), up to 65 characters. Same limits as `search`.
      # https://developer.pagbank.com.br/reference/listar-assinantes
      # D-8, observed in the sandbox: the filter works, but `result_set.total` counts
      # every subscriber, not the matches. A plausible wrong count is worse than none,
      # so `total` is always nil here; count `items`.
      def search_by_reference_id(reference_id, offset: nil, limit: nil, context: {})
        check_reference_id(reference_id)
        check_page(offset, limit)
        search_page('customers.search_by_reference_id', context, total: false,
          query: { reference_id:, offset:, limit: })
      end

      private

      def list(service, context)
        paginate('customers', Customer, service:, endpoint: '/customers', context:)
      end

      def search_page(service, context, total: true, **request)
        result = search_result(@client.request(
          service:, method: 'GET', endpoint: '/customers', context:, **request,
        ))
        total ? result : result.with(total: nil)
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

      # Only the Latin combining marks (U+0300 to U+036F): other scripts keep theirs.
      def without_accents(term)
        term.unicode_normalize(:nfd).gsub(/[\u0300-\u036F]/, '').unicode_normalize(:nfc)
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
    end
  end
end
