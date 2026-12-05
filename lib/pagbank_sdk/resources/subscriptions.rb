# frozen_string_literal: true

require 'pagbank_sdk/records/invoice'
require 'pagbank_sdk/records/subscription'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # Payloads go as given, with the API names. After a NetworkError or a ServerError
    # in a write, the outcome is unknown: reconcile before trying again.
    class Subscriptions < Base
      # The documented limit of the cancellation key; the other writes take 200.
      # https://developer.pagbank.com.br/reference/cancelar-assinatura
      CANCEL_KEY_LENGTH = 64

      # A 2xx without `id` raises InvalidResponse: the subscription may exist.
      # A `security_code` that is not a String of 3 or 4 digits is refused, as in
      # Customers, both in `payment_method` and in `customer.billing_info`.
      # https://developer.pagbank.com.br/reference/criar-assinatura
      # [ASSUMPTION https://developer.pagbank.com.br/reference/criar-assinatura] P-2:
      # the page types `security_code` as integer.
      # TODO: validate the String in the sandbox before 0.1.0 (docs/DEBITOS.md).
      def create(payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        key = resolve_key(idempotency, idempotency_key)
        Subscription.new(@client.request(
          service: 'subscriptions.create', method: 'POST', endpoint: '/subscriptions',
          payload:, idempotency_key: key, expect: 'id', context:,
          check: method(:check_cards)
        ))
      end

      # [ASSUMPTION https://developer.pagbank.com.br/reference/consultar-assinatura]
      # P-20: the page has no response schema; the fields were seen in the sandbox.
      # TODO: confirm in production before 0.1.0 (docs/DEBITOS.md).
      def find(id, context: {})
        Subscription.new(@client.request(
          service: 'subscriptions.find', method: 'GET',
          endpoint: '/subscriptions/{id}', params: { id: }, expect: 'id', context:
        ))
      end

      # Every subscription, page by page. Raises where the listing cannot be completed,
      # after having yielded the previous pages. Without a block, an Enumerator.
      # The page documents neither pagination nor a response; the `subscriptions` key
      # and the pagination of `customers` were seen in the sandbox.
      # https://developer.pagbank.com.br/reference/listar-assinaturas
      def each(context: {}, &block)
        listing = list('subscriptions.each', context)
        block ? listing.each(&block) : listing
      end

      # The whole listing, or an error; never a part of it.
      def all(context: {})
        list('subscriptions.all', context).to_a
      end

      # Irreversible: a canceled subscription cannot be reactivated. Any 2xx is a
      # success, so the Subscription may come back empty.
      # https://developer.pagbank.com.br/reference/cancelar-assinatura
      # [ASSUMPTION https://developer.pagbank.com.br/reference/cancelar-assinatura]
      # P-15: a PUT without body is accepted.
      # TODO: validate in the sandbox before 0.1.0 (docs/DEBITOS.md).
      def cancel(id, idempotency: nil, idempotency_key: nil, context: {})
        key = resolve_key(idempotency, idempotency_key,
          maximum_length: CANCEL_KEY_LENGTH)
        Subscription.new(@client.request(
          service: 'subscriptions.cancel', method: 'PUT',
          endpoint: '/subscriptions/{id}/cancel', params: { id: },
          idempotency_key: key, expect: :any, context:
        ))
      end

      # Every invoice of one subscription, or an error; never a part of them.
      # https://developer.pagbank.com.br/reference/listar-faturas-de-assinatura
      # [ASSUMPTION https://developer.pagbank.com.br/reference/listar-faturas-de-assinatura]
      # P-5: the page has no response schema; the `invoices` key was seen in the sandbox.
      # TODO: confirm in production before 0.1.0 (docs/DEBITOS.md).
      def invoices(id, context: {})
        paginate('invoices', Invoice,
          service: 'subscriptions.invoices',
          endpoint: '/subscriptions/{id}/invoices', params: { id: }, context:).to_a
      end

      private

      def list(service, context)
        paginate('subscriptions', Subscription,
          service:, endpoint: '/subscriptions', context:)
      end

      def check_cards(sent)
        check_security_codes(sent['payment_method'])
        customer = sent['customer']
        check_security_codes(customer['billing_info']) if customer.is_a?(Hash)
      end
    end
  end
end
