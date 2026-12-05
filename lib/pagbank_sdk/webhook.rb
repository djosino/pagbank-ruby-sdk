# frozen_string_literal: true

require 'json'
require 'pagbank_sdk/errors'
require 'pagbank_sdk/webhook/event'
require 'pagbank_sdk/webhook/events'
require 'pagbank_sdk/webhook/public_key'
require 'pagbank_sdk/webhook/signature'

module PagBankSDK
  # Reads and authenticates PagBank notifications. The endpoint, its authentication and
  # what each event does belong to the consumer.
  module Webhook
    # Takes the raw body or an already parsed Hash with String keys.
    def self.parse(body)
      return Event.new(body) if body.is_a?(Hash)

      Event.new(parse_json(body.to_s.dup.force_encoding(Encoding::UTF_8)))
    end

    # See Signature.valid?.
    def self.valid_signature?(raw_body, header, public_key)
      Signature.valid?(raw_body, header, public_key)
    end

    # See PublicKey.fetch.
    def self.fetch_public_key(token:, environment: nil, base_url: nil)
      PublicKey.fetch(token:, environment:, base_url:)
    end

    # The parser error quotes the body, so it is not chained.
    def self.parse_json(text)
      return JSON.parse(text) if text.valid_encoding?

      raise InvalidResponse, 'webhook body is not valid JSON'
    rescue JSON::ParserError
      raise InvalidResponse.new('webhook body is not valid JSON'), cause: nil
    end
    private_class_method :parse_json
  end
end
