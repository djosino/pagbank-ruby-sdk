# frozen_string_literal: true

require 'pagbank_sdk/idempotency_key'

module PagBankSDK
  module Resources
    # Holds only the client, so a resource is as shareable between threads as it is.
    class Base
      def initialize(client)
        @client = client
        freeze
      end

      private

      # A nil payload would send a write without a body.
      def check_payload(payload, type)
        raise ArgumentError, "payload must be a #{type}" unless payload.is_a?(type)
      end

      def resolve_key(parts, key, required: true)
        IdempotencyKey.resolve(
          namespace: @client.idempotency_namespace, parts:, key:, required:,
        )
      end
    end
  end
end
