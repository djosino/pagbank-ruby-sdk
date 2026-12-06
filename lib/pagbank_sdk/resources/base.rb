# frozen_string_literal: true

require 'pagbank_sdk/errors'
require 'pagbank_sdk/idempotency_key'
require 'pagbank_sdk/pagination'

module PagBankSDK
  module Resources
    # Holds only the client, so a resource is as shareable between threads as it is.
    class Base
      SECURITY_CODE = /\A[0-9]{3,4}\z/
      SECURITY_CODE_NAMES = [:security_code, 'security_code'].freeze

      def initialize(client)
        @client = client
        freeze
      end

      private

      # A lazy listing of `record` objects: see Pagination. The Array is under `key`.
      # `filter` goes on every page, beside `offset` and `limit`.
      def paginate(key, record, filter: {}, **request)
        pages = Pagination.new(key) do |query|
          @client.request(method: 'GET', query: filter.merge(query), **request)
        end
        Enumerator.new do |yielder|
          pages.each { |item| yielder << record.new(item) }
        end
      end

      # A nil payload would send a write without a body.
      def check_payload(payload, type)
        raise ArgumentError, "payload must be a #{type}" unless payload.is_a?(type)
      end

      def resolve_key(parts, key, **)
        IdempotencyKey.resolve(
          namespace: @client.idempotency_namespace, parts:, key:, **,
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
