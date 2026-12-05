# frozen_string_literal: true

require 'pagbank_sdk/errors'
require 'pagbank_sdk/records/customer'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # Payloads go as given, with the API names, or not at all: a `security_code` that
    # is not a String of 3 or 4 digits is refused, never converted. The documentation
    # types it as integer, which would drop leading zeros (P-2).
    # TODO: validate the String in the sandbox before 0.1.0 (docs/DEBITOS.md).
    # [ASSUMPTION https://developer.pagbank.com.br/reference/criar-assinante] P-18:
    # `security_code` goes along with `encrypted`, though the page also says that no
    # other parameter should be sent with it.
    # TODO: validate the pair in the sandbox before 0.1.0 (docs/DEBITOS.md).
    class Customers < Base
      SECURITY_CODE = /\A[0-9]{3,4}\z/
      SECURITY_CODE_NAMES = [:security_code, 'security_code'].freeze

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

      private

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
