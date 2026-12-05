# frozen_string_literal: true

require 'pagbank_sdk/records/plan'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # Whether to create or reuse a plan is up to the application.
    # https://developer.pagbank.com.br/reference/criar-plano
    class Plans < Base
      # [ASSUMPTION https://developer.pagbank.com.br/reference/criar-plano] P-17: the
      # page documents the 200 as `{}`; the plan object with `id` is expected.
      # TODO: validate in the sandbox before 0.1.0 (docs/DEBITOS.md).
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
