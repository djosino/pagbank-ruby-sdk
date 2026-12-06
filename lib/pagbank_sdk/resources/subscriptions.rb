# frozen_string_literal: true

require 'json'
require 'pagbank_sdk/errors'
require 'pagbank_sdk/records/invoice'
require 'pagbank_sdk/records/subscription'
require 'pagbank_sdk/resources/base'
require 'pagbank_sdk/subscription_result'

module PagBankSDK
  module Resources
    # Payloads go as given, with the API names. After a NetworkError or a ServerError
    # in a write, the outcome is unknown: reconcile before trying again.
    class Subscriptions < Base
      # The documented limit of the cancellation key; the other writes take 200.
      # https://developer.pagbank.com.br/reference/cancelar-assinatura
      CANCEL_KEY_LENGTH = 64
      # https://developer.pagbank.com.br/reference/criar-assinatura
      REFERENCE_ID_LENGTH = 65

      # A 2xx without `id` raises InvalidResponse: the subscription may exist.
      # A `security_code` that is not a String of 3 or 4 digits is refused, as in
      # Customers, both in `payment_method` and in `customer.billing_info`.
      # https://developer.pagbank.com.br/reference/criar-assinatura
      # The page types `security_code` as integer; the sandbox accepted the String
      # (201, ACTIVE, first invoice paid with a test card).
      def create(payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        key = resolve_key(idempotency, idempotency_key)
        post(payload, key, context)
      end

      # The path to take when a creation may already have happened (a NetworkError, a
      # ServerError or an InvalidResponse in `create`): lists the subscriptions the
      # `reference_id` filter returns, all of its pages, and creates only if none of
      # them carries the payload's `reference_id`. The PagBank key does not deduplicate
      # and the `reference_id` is not unique (D-9).
      # - none found: creates, with the same key as `create`;
      # - one found, of the same `customer.id` (any status): returns it with
      #   `created?` false and sends nothing;
      # - one found of another customer, or more than one: AmbiguousSubscription;
      # - a listing that cannot be completed: IncompleteListing, and nothing is created.
      # Nothing is repeated by the gem. Two calls at the same time with the same
      # `reference_id` can still both create: serialize them in the application.
      # https://developer.pagbank.com.br/reference/listar-assinaturas
      # P-21, observed in the sandbox: a subscription created while the client gave up
      # (timeout) showed in the first listing afterwards, a few seconds later. The page
      # says nothing about it.
      # P-22, observed in the sandbox: the filter returns every subscription whose
      # reference_id contains the value (case sensitive, any status), with the filtered
      # `total`; the match here is exact, so the extra ones are ignored. The page
      # describes the parameter as meant for imported data.
      # TODO: confirm P-21 and P-22 in production before 0.1.0 (docs/DEBITOS.md).
      def create_or_find(payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        key = resolve_key(idempotency, idempotency_key)
        sent = as_sent(payload)
        check_cards(sent)
        reference_id, customer_id = reconciliation_target(sent)
        found = list('subscriptions.reconcile', context, filter: { reference_id: })
                .to_a.select { |subscription| subscription.reference_id == reference_id }
        if found.empty?
          return SubscriptionResult.new(subscription: post(payload, key, context),
            created: true)
        end

        SubscriptionResult.new(subscription: the_one(found, customer_id), created: false)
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
      # The PUT without body was accepted in the sandbox, with a 204 (P-15).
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

      def post(payload, key, context)
        Subscription.new(@client.request(
          service: 'subscriptions.create', method: 'POST', endpoint: '/subscriptions',
          payload:, idempotency_key: key, expect: 'id', context:,
          check: method(:check_cards)
        ))
      end

      # The payload as the transport will send it, so that the keys are Strings whatever
      # the caller used. Neither error quotes the payload.
      def as_sent(payload)
        JSON.parse(JSON.generate(payload))
      rescue JSON::GeneratorError, JSON::ParserError, EncodingError
        raise InvalidInput.new('payload cannot be encoded as JSON'), cause: nil
      end

      def reconciliation_target(sent)
        reference_id = sent['reference_id']
        customer = sent['customer']
        customer_id = customer['id'] if customer.is_a?(Hash)
        unless filled?(reference_id) && reference_id.length <= REFERENCE_ID_LENGTH
          raise InvalidInput,
            'reference_id must be a non-blank String of up to 65 characters'
        end
        raise InvalidInput, 'customer.id must be a non-blank String' unless
          filled?(customer_id)

        [reference_id, customer_id]
      end

      def filled?(value)
        value.is_a?(String) && !value.strip.empty?
      end

      # Only PagBank ids go in the error: neither the reference_id nor personal data.
      def the_one(found, customer_id)
        ids = found.map(&:id)
        if found.size > 1
          raise AmbiguousSubscription.new(
            "#{found.size} subscriptions already carry this reference_id", ids:
          )
        end
        return found.first if found.first.customer_id == customer_id

        raise AmbiguousSubscription.new(
          'a subscription with this reference_id belongs to another customer', ids:
        )
      end

      def list(service, context, filter: {})
        paginate('subscriptions', Subscription,
          service:, endpoint: '/subscriptions', context:, filter:)
      end

      def check_cards(sent)
        check_security_codes(sent['payment_method'])
        customer = sent['customer']
        check_security_codes(customer['billing_info']) if customer.is_a?(Hash)
      end
    end
  end
end
