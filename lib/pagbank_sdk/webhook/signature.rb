# frozen_string_literal: true

require 'openssl'

module PagBankSDK
  module Webhook
    # The `x-payload-signature` header: ECDSA with SHA-256 over the raw body.
    # https://developer.pagbank.com.br/reference/validacao-de-autenticidade
    module Signature
      # raw_body:   the bytes received, before any parse
      # header:     one Base64 signature, or several separated by commas (key rotation)
      # public_key: Base64 of the X.509 DER (SubjectPublicKeyInfo)
      #
      # Anything invalid is false, never an exception.
      def self.valid?(raw_body, header, public_key)
        key = read_key(public_key)
        return false unless key && raw_body.is_a?(String) && header.is_a?(String)

        header.b.gsub(/\s/, '').split(',').any? do |signature|
          verified?(key, signature, raw_body)
        end
      end

      # TODO: a private EC key is accepted too, hiding a configuration mistake
      # (docs/DEBITOS.md).
      def self.read_key(public_key)
        return unless public_key.is_a?(String)

        # The empty password stops OpenSSL from prompting for one on the terminal.
        key = OpenSSL::PKey.read(public_key.b.gsub(/\s/, '').unpack1('m0'), '')
        # Another key type would silently verify with another algorithm.
        key if key.is_a?(OpenSSL::PKey::EC)
      rescue ArgumentError, OpenSSL::OpenSSLError
        nil
      end

      # Rescued per signature: a broken one must not discard the others.
      def self.verified?(key, signature, raw_body)
        key.verify('SHA256', signature.unpack1('m0'), raw_body)
      rescue ArgumentError, OpenSSL::OpenSSLError
        false
      end
      private_class_method :read_key, :verified?
    end
  end
end
