# frozen_string_literal: true

require 'pagbank_sdk/configuration'
require 'pagbank_sdk/errors'
require 'pagbank_sdk/transport'

module PagBankSDK
  module Webhook
    # The key that verifies notifications. It lives on another host than the
    # subscriptions API; the production one is not documented, so it needs `base_url`
    # (P-10).
    # https://developer.pagbank.com.br/reference/consultar-chave-publica
    module PublicKey
      HOSTS = { sandbox: 'https://sandbox.api.pagseguro.com' }.freeze
      TIMEOUTS = { open_timeout: 5, read_timeout: 10, write_timeout: 10 }.freeze
      # The type goes in the path, as `consultar-chave-publica` documents. The
      # `?type=webhook` of `validacao-de-autenticidade` is not a route: the gateway
      # answered 403 to it in the sandbox (2026-12-06, P-10).
      ENDPOINT = '/public-keys/webhook'

      def self.fetch(token:, environment: nil, base_url: nil)
        base = Configuration.resolve_base_url(environment:, base_url:, hosts: HOSTS)
        transport = Transport.new(Configuration.new(token:, base_url: base, **TIMEOUTS))
        transport.call(
          service: 'webhook.fetch_public_key', method: 'GET', endpoint: ENDPOINT,
          expect: 'public_key', read: method(:read_key)
        )
      end

      # A non-String key would make every signature be refused with no error.
      def self.read_key(body)
        key = body['public_key']
        return key if key.is_a?(String)

        raise InvalidResponse, 'PagBank unreadable response (no public_key)'
      end
      private_class_method :read_key
    end
  end
end
