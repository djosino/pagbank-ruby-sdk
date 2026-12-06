# frozen_string_literal: true

require 'uri'
require 'pagbank_sdk/idempotency_key'

module PagBankSDK
  # Validated, immutable settings of one client: one per environment and account.
  class Configuration
    # Production comes from
    # https://developer.pagbank.com.br/docs/criptografia-e-chave-publica, by maintainer
    # decision (P-1): ambientes-disponiveis does not list the subscriptions API, so do
    # not "fix" it to api.pagseguro.com. Not yet seen in a real request.
    SUBSCRIPTION_HOSTS = {
      sandbox: 'https://sandbox.api.assinaturas.pagseguro.com',
      production: 'https://api.assinaturas.pagseguro.com',
    }.freeze

    # `base_url` wins over `environment`; there is no default, so nobody reaches the
    # sandbox by accident. `hosts` maps the environments that have a confirmed URL.
    def self.resolve_base_url(environment:, base_url:, hosts:)
      return validate_url(base_url) unless base_url.nil?

      hosts.fetch(environment) do
        raise ArgumentError,
          "pass base_url or one of these environments: #{hosts.keys.join(', ')}"
      end
    end

    # The URL is never echoed back: it may carry credentials.
    def self.validate_url(url)
      uri = URI.parse(url.to_s)
      valid = uri.is_a?(URI::HTTPS) && !uri.host.to_s.empty? &&
              [uri.userinfo, uri.query, uri.fragment].none?
      return url.to_s.chomp('/').freeze if valid

      raise ArgumentError, 'base_url must be a plain https URL'
    rescue URI::InvalidURIError
      raise ArgumentError, 'base_url must be a plain https URL', cause: nil
    end

    attr_reader :token, :base_url, :idempotency_namespace, :timeouts, :logger, :on_request

    def initialize(token:, base_url:, idempotency_namespace: nil, logger: nil,
      on_request: nil, **timeouts)
      # Whitespace or control characters would break the Authorization header.
      unless token.is_a?(String) && token.match?(/\A[[:graph:]]+\z/)
        raise ArgumentError, 'token must be a non-empty String without spaces'
      end

      # Fails here rather than on the first write.
      unless idempotency_namespace.nil?
        IdempotencyKey.validate_namespace(idempotency_namespace)
      end

      @token = token.dup.freeze
      @base_url = base_url
      @idempotency_namespace = idempotency_namespace&.dup&.freeze
      @timeouts = timeouts.freeze
      @logger = logger
      @on_request = on_request
      freeze
    end

    def inspect
      "#<#{self.class.name} base_url=#{base_url.inspect}>"
    end
  end
end
