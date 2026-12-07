# frozen_string_literal: true

require 'pagbank_sdk/errors'
require 'pagbank_sdk/plan_result'
require 'pagbank_sdk/records/plan'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # https://developer.pagbank.com.br/reference/criar-plano
    class Plans < Base
      # https://developer.pagbank.com.br/reference/criar-plano
      REFERENCE_ID_LENGTH = 65
      # [ASSUMPTION https://developer.pagbank.com.br/reference/criar-plano]
      # The page gives MONTH and 1 as the defaults of `interval`; a plan created without
      # it was not compared in the sandbox. Wrong defaults raise AmbiguousPlan: nothing
      # is created twice. P-24 (docs/PENDENCIAS-PAGBANK.md).
      DEFAULT_INTERVAL = { 'unit' => 'MONTH', 'length' => 1 }.freeze

      # The page documents the 200 as `{}`; the sandbox answers 201 with the plan and
      # its `id`. It did not deduplicate a repeated `idempotency-key` (D-9): to try
      # again after a NetworkError, a ServerError or an InvalidResponse, use
      # `create_or_find`.
      def create(payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        key = resolve_key(idempotency, idempotency_key, required: false)
        post(payload, key, context)
      end

      # The path to take when a creation may already have happened: lists the plans the
      # `reference_id` filter returns, all of its pages, and creates only if none of
      # them carries the payload's `reference_id`. The PagBank key does not deduplicate
      # and the `reference_id` is not unique (D-9).
      # - none found: creates, with the same key as `create` (if any);
      # - one found (any status, INACTIVE included) with the payload's `amount.value`
      #   and `interval`: returns it with `created?` false and sends nothing;
      # - one found with another amount or interval, or more than one: AmbiguousPlan;
      # - a listing that cannot be completed: IncompleteListing, and nothing is created.
      # Nothing is repeated by the gem. Two calls at the same time with the same
      # `reference_id` can still both create: serialize them in the application.
      # https://developer.pagbank.com.br/reference/listar-planos
      # Observed in the sandbox (issue #61 measurement): a plan created while the client
      # gave up (timeout) showed in the first listing afterwards; the filter returns
      # every plan whose reference_id contains the value (case sensitive, any status),
      # with the filtered `total`, and pages by page number (P-21, P-22). A reference_id
      # the POST refuses (`.`, space) comes back empty from the filter and then 400 from
      # the POST, before creating: the gem does not check the characters.
      # TODO: confirm P-21 and P-22 in production before 0.1.0 (docs/DEBITOS.md).
      def create_or_find(payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        key = resolve_key(idempotency, idempotency_key, required: false)
        sent = as_sent(payload)
        reference_id = reconciliation_reference(sent, REFERENCE_ID_LENGTH)
        terms = terms_of(sent)
        listing = paginate('plans', Plan, service: 'plans.reconcile', endpoint: '/plans',
          context:, filter: { reference_id: })
        found = exact_matches(listing, reference_id)
        return PlanResult.new(plan: post(payload, key, context), created: true) if
          found.empty?

        PlanResult.new(plan: the_one(found, terms), created: false)
      end

      private

      def post(payload, key, context)
        Plan.new(@client.request(
          service: 'plans.create', method: 'POST', endpoint: '/plans',
          payload:, idempotency_key: key, expect: 'id', context:
        ))
      end

      # What a found plan must share with the payload to be the one asked for. The
      # `name` is left out: a PUT changes it and the plan stays the same.
      def terms_of(sent)
        amount = sent['amount']
        value = amount['value'] if amount.is_a?(Hash)
        raise InvalidInput, 'amount.value must be an Integer' unless value.is_a?(Integer)

        interval = sent.fetch('interval', {})
        raise InvalidInput, 'interval must be an object' unless interval.is_a?(Hash)

        [value, DEFAULT_INTERVAL.merge(interval).values_at('unit', 'length')]
      end

      # Only PagBank ids go in the error: neither the reference_id nor the amount.
      def the_one(found, terms)
        ids = found.map(&:id)
        if found.size > 1
          raise AmbiguousPlan.new("#{found.size} plans already carry this reference_id",
            ids:)
        end
        plan = found.first
        return plan if terms_of_found(plan) == terms

        raise AmbiguousPlan.new(
          'a plan with this reference_id has another amount or interval', ids:
        )
      end

      def terms_of_found(plan)
        interval = plan.to_h['interval']
        unit, length = interval.values_at('unit', 'length') if interval.is_a?(Hash)
        [plan.amount_cents, [unit, length]]
      end
    end
  end
end
