# frozen_string_literal: true

require 'digest/sha1'

module PagBankSDK
  # Deterministic keys for the `idempotency-key` header (docs/ESPECIFICACAO.md §6).
  # Changing the derivation would let a retry charge or refund twice.
  # No message here echoes a part or a key: parts may carry the encrypted card.
  module IdempotencyKey
    NAMESPACE = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/
    # The API refuses anything else, hyphens included (D-2).
    # https://developer.pagbank.com.br/reference/criar-estorno-de-pagamento
    EXPLICIT = /\A[A-Za-z0-9]+\z/
    MAXIMUM_LENGTH = 200

    # UUID v5 (RFC 4122) of the parts joined by ":", as 32 hex characters.
    def self.for(namespace, *parts)
      validate_namespace(namespace)
      # Bytes, so that parts in different encodings can be joined.
      texts = parts.map { |part| part.to_s.b }
      if texts.empty? || texts.any?(&:empty?)
        raise ArgumentError, 'idempotency parts must not be nil or empty'
      end

      uuid_v5([namespace.delete('-')].pack('H*'), texts.join(':'))
    end

    # The key of one write, from `idempotency:` (parts) or `idempotency_key:` (ready),
    # never both. Returns nil only when neither is given and `required` is false.
    def self.resolve(namespace:, parts: nil, key: nil, required: true,
      maximum_length: MAXIMUM_LENGTH)
      if !parts.nil? && !key.nil?
        raise ArgumentError, 'pass idempotency or idempotency_key, not both'
      end
      return explicit(key, maximum_length) unless key.nil?
      return self.for(namespace, *parts) unless parts.nil?

      raise ArgumentError, 'pass idempotency or idempotency_key' if required
    end

    def self.validate_namespace(namespace)
      return if namespace.is_a?(String) && namespace.b.match?(NAMESPACE)

      raise ArgumentError, 'idempotency namespace must be a UUID String'
    end

    def self.explicit(key, maximum_length)
      valid = key.is_a?(String) && key.b.match?(EXPLICIT) && key.length <= maximum_length
      return key if valid

      raise ArgumentError,
        "idempotency_key must be 1 to #{maximum_length} alphanumeric characters"
    end

    def self.uuid_v5(namespace_bytes, name)
      bytes = Digest::SHA1.digest(namespace_bytes + name).bytes.first(16)
      bytes[6] = (bytes[6] & 0x0f) | 0x50
      bytes[8] = (bytes[8] & 0x3f) | 0x80
      bytes.pack('C*').unpack1('H*')
    end

    private_class_method :explicit, :uuid_v5
  end
end
