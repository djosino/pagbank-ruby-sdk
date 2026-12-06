# frozen_string_literal: true

require 'pagbank_sdk/records/plan'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # Whether to create or reuse a plan is up to the application.
    # https://developer.pagbank.com.br/reference/criar-plano
    class Plans < Base
      # The page documents the 200 as `{}`; the sandbox answers 201 with the plan and
      # its `id`. It did not deduplicate a repeated `idempotency-key` (D-9).
      def create(payload, idempotency: nil, idempotency_key: nil, context: {})
        check_payload(payload, Hash)
        key = resolve_key(idempotency, idempotency_key, required: false)
        Plan.new(@client.request(
          service: 'plans.create', method: 'POST', endpoint: '/plans',
          payload:, idempotency_key: key, expect: 'id', context:
        ))
      end
    end
  end
end
