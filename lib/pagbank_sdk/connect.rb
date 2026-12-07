# frozen_string_literal: true

require 'openssl'
require 'pagbank_sdk/configuration'
require 'pagbank_sdk/errors'
require 'pagbank_sdk/transport'

module PagBankSDK
  # Connect challenge: a short lived access token plus a challenge encrypted with the
  # application's public key. Keeping the private key and publishing the public one
  # are up to the application.
  # https://developer.pagbank.com.br/docs/connect-challenge
  class Connect
    # Fixed hosts of both environments, by maintainer decision (P-11). Do not switch
    # to secure.*: https://developer.pagbank.com.br/reference/obter-access-token
    # documents /oauth2/token without it, and in the sandbox (2026-12-07) secure.*
    # dropped the TLS connection without a client certificate while the general host
    # served the route.
    HOSTS = {
      sandbox: 'https://sandbox.api.pagseguro.com',
      production: 'https://api.pagseguro.com',
    }.freeze

    # RSA-OAEP with SHA-256 in both the hash and MGF1; OpenSSL defaults to SHA-1.
    OAEP = {
      'rsa_padding_mode' => 'oaep',
      'rsa_oaep_md' => 'sha256',
      'rsa_mgf1_md' => 'sha256',
    }.freeze

    # https://developer.pagbank.com.br/docs/connect-challenge
    MINIMUM_KEY_BITS = 2048

    # Both values are credentials, so neither is ever shown.
    Result = Data.define(:access_token, :challenge) do
      def inspect
        "#<#{self.class.name}>"
      end
      alias_method :to_s, :inspect

      # Data brings its own pretty_print, which would list the values.
      def pretty_print(printer)
        printer.text(inspect)
      end
    end

    # PEM of the public key (X.509) derived from the private one.
    def self.public_key_for(private_key_pem)
      private_key(private_key_pem).public_to_pem
    end

    # `private_key` is a PEM String or an OpenSSL::PKey::RSA.
    def self.decrypt(encrypted_base64, private_key)
      key = self.private_key(private_key)
      begin
        bytes = encrypted_base64.to_s.gsub(/\s/, '').unpack1('m0')
        text = key.decrypt(bytes, OAEP).force_encoding(Encoding::UTF_8)
        text.valid_encoding? ? text : text.b
      rescue OpenSSL::OpenSSLError, ArgumentError
        raise Error.new('could not decrypt the challenge'), cause: nil
      end
    end

    # The empty passphrase keeps OpenSSL from prompting on the terminal.
    def self.private_key(source)
      key = source.is_a?(String) ? OpenSSL::PKey.read(source, '') : source
      unless key.is_a?(OpenSSL::PKey::RSA) && key.private?
        raise ArgumentError, 'private_key must be an unencrypted RSA private key'
      end
      return key if key.n.num_bits >= MINIMUM_KEY_BITS

      raise ArgumentError, "private_key must have at least #{MINIMUM_KEY_BITS} bits"
    rescue OpenSSL::PKey::PKeyError
      raise ArgumentError, 'private_key must be an unencrypted RSA private key',
        cause: nil
    end

    attr_reader :base_url

    def initialize(token:, private_key:, environment: nil, client_id: nil,
      client_secret: nil, base_url: nil, open_timeout: 5, read_timeout: 10,
      write_timeout: 10, logger: nil, on_request: nil)
      @base_url = Configuration.resolve_base_url(environment:, base_url:, hosts: HOSTS)
      @private_key = self.class.private_key(private_key)
      # https://developer.pagbank.com.br/reference/obter-access-token
      @headers = {
        'X_CLIENT_ID' => header_value(:client_id, client_id),
        'X_CLIENT_SECRET' => header_value(:client_secret, client_secret),
      }.compact.freeze
      @transport = Transport.new(
        Configuration.new(token:, base_url: @base_url, logger:, on_request:,
          open_timeout:, read_timeout:, write_timeout:),
      )
      freeze
    end

    # The token is short lived, so nothing is cached: call it right before using it.
    # Observed in the sandbox (2026-12-07, P-11): the API token is checked as Bearer and
    # this body passes validation; any other scope, or `grand_type` as the guide spells
    # it, is a 400. Without the public key URL registered for the account, the answer is
    # 404 41013 not_found_url, raised as NotFound.
    # [ASSUMPTION https://developer.pagbank.com.br/reference/obter-access-token] the
    # response fields: no challenge was issued in the sandbox yet.
    # TODO: read a real challenge response in the sandbox (docs/DEBITOS.md).
    def challenge(context: {})
      @transport.call(
        service: 'connect.challenge', method: 'POST',
        endpoint: Transport::TOKEN_ENDPOINT, headers: @headers,
        payload: { grant_type: 'challenge', scope: 'certificate.create' },
        expect: 'challenge', read: method(:read_result), context:
      )
    end

    def inspect
      "#<#{self.class.name} base_url=#{base_url.inspect}>"
    end

    private

    # nil means "do not send the header". The accepted format is the gem's choice, the
    # same as the token's: anything else breaks the header only at request time. The
    # message names the parameter, never the value.
    def header_value(name, value)
      return if value.nil?
      return value.dup.freeze if value.is_a?(String) && value.valid_encoding? &&
                                 value.match?(/\A[[:graph:]]+\z/)

      raise ArgumentError, "#{name} must be a non-empty String without spaces"
    end

    def read_result(body)
      access_token = body['access_token']
      unless access_token.is_a?(String) && !access_token.empty?
        raise InvalidResponse, 'PagBank unreadable response (no access_token)'
      end

      Result.new(
        access_token:,
        challenge: self.class.decrypt(body['challenge'], @private_key),
      )
    end
  end
end
