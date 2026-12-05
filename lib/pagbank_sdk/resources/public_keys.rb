# frozen_string_literal: true

require 'pagbank_sdk/errors'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # The key that encrypts cards. The gem never creates one on its own.
    class PublicKeys < Base
      # https://developer.pagbank.com.br/reference/consultar-chave-publica-pagamento-recorrente
      def fetch(context: {})
        request('public_keys.fetch', 'GET', context)
      end

      # https://developer.pagbank.com.br/reference/criar-chave-publica-pagamento-recorrente
      # [ASSUMPTION] P-8, P-15: whether this rotates the key is not documented, and
      # the PUT without a body was not tried.
      # TODO: validate in the sandbox before 0.1.0 (docs/DEBITOS.md).
      def create(context: {})
        request('public_keys.create', 'PUT', context)
      end

      private

      def request(service, method, context)
        body = @client.request(
          service:, method:, endpoint: '/public-keys', expect: 'public_key', context:,
        )
        key = body['public_key']
        return key if key.is_a?(String)

        raise InvalidResponse, 'PagBank unreadable response (no public_key)'
      end
    end
  end
end
