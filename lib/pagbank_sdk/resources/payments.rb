# frozen_string_literal: true

require 'pagbank_sdk/records/refund'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # Which payment to refund, and when to block it, is up to the application.
    class Payments < Base
      # Full refunds only: `payload` is `{ amount: { value:, currency: } }` with the
      # whole amount in cents. Any 2xx is a success, so the Refund may come back
      # empty. After a NetworkError or a ServerError the outcome is unknown.
      # https://developer.pagbank.com.br/reference/criar-estorno-de-pagamento
      # `amount` is sent, though the page says it may be omitted: the sandbox accepted
      # it (201, status SUCCESS).
      def refund(id, payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        key = resolve_key(idempotency, idempotency_key)
        Refund.new(@client.request(
          service: 'payments.refund', method: 'POST',
          endpoint: '/payments/{id}/refunds', params: { id: },
          payload:, idempotency_key: key, expect: :any, context:
        ))
      end
    end
  end
end
