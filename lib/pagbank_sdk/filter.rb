# frozen_string_literal: true

module PagBankSDK
  # Masks card and personal data (docs/ESPECIFICACAO.md §9) in copies of what was sent
  # and received. When in doubt it masks.
  class Filter
    MASK = '[FILTERED]'
    PARTIAL_KEYS = %w[
      encrypted security_code token secret password challenge cvv cvc card_number cpf
      tax_id email passw _key crypt salt certificate otp ssn
    ].freeze
    EXACT_KEYS = %w[
      name number first_digits last_digits exp_month exp_year holder phones birth_date
      address
    ].freeze
    EMAIL = /[^\s@<>"',;:()]+@[^\s@<>"',;:()]+/
    # 11 or more digits, even split by spaces or punctuation (CPF, card number).
    LONG_NUMBER = %r{\d(?:[ ./-]*\d){10,}}
    # Shorter values would blank unrelated text. The CVV is the exception below.
    MINIMUM_SECRET = 4
    # Erased whatever their length.
    CVV_KEYS = %w[security_code cvv cvc].freeze

    def self.sensitive_key?(key)
      name = key.to_s.downcase
      EXACT_KEYS.include?(name) || PARTIAL_KEYS.any? { |part| name.include?(part) }
    end

    # `secrets` are literal values that must not survive even if the API echoes them
    # under another key: the token, the search term and the sensitive request fields.
    def initialize(secrets: [], request: nil)
      found = secrets + sensitive_values(request)
      @secrets = found.map(&:to_s).select { |value| value.length >= MINIMUM_SECRET }
                      .uniq.sort_by { |value| -value.length }
      @cvvs = cvv_values(request).uniq
      # Not inside a longer number, so that amounts and ids survive.
      @cvv_patterns = @cvvs.map { |cvv| /(?<!\d)#{Regexp.escape(cvv)}(?!\d)/ }
    end

    # Returns a deep copy of parsed JSON.
    def call(value)
      case value
      when Hash then value.to_h { |key, item| [key, entry(key, item)] }
      when Array then value.map { |item| call(item) }
      when String then scrub(value)
      when Numeric then number(value)
      else value
      end
    end

    # Free text from the API, such as error_messages[].description.
    def text(value)
      return if value.nil?

      scrub(value.to_s).gsub(EMAIL, MASK).gsub(LONG_NUMBER, MASK)
    end

    def inspect
      "#<#{self.class.name}>"
    end

    private

    def entry(key, value)
      return value.nil? ? nil : MASK if self.class.sensitive_key?(key)
      return value.map { |item| error_message(item) } if error_list?(key, value)

      call(value)
    end

    def error_list?(key, value)
      key.to_s == 'error_messages' && value.is_a?(Array)
    end

    def error_message(item)
      return text(item) unless item.is_a?(Hash)

      item.to_h do |key, value|
        [key, value.is_a?(String) ? text(value) : entry(key, value)]
      end
    end

    # Whole value only: a short secret such as a year would blank unrelated amounts.
    # A CVV sent as "047" may come back as 47.
    def number(value)
      secret = @secrets.include?(value.to_s) ||
               @cvvs.any? { |cvv| value == Integer(cvv, 10, exception: false) }
      secret ? MASK : value
    end

    def scrub(string)
      patterns = @secrets + @cvv_patterns
      patterns.reduce(string.scrub) { |result, secret| result.gsub(secret, MASK) }
    end

    # With and without leading zeros: "047", 47 and "47" are the same code.
    def cvv_values(value)
      case value
      when Hash
        value.flat_map do |key, item|
          name = key.to_s.downcase
          next cvv_values(item) unless CVV_KEYS.any? { |part| name.include?(part) }

          cvv_forms(item.to_s)
        end
      when Array then value.flat_map { |item| cvv_values(item) }
      else []
      end
    end

    def cvv_forms(code)
      return [] if code.empty?

      [code, code.rjust(3, '0'), code.sub(/\A0+(?=\d)/, '')]
    end

    def sensitive_values(value, sensitive: false)
      case value
      when Hash
        value.flat_map do |key, item|
          sensitive_values(item, sensitive: sensitive || self.class.sensitive_key?(key))
        end
      when Array then value.flat_map { |item| sensitive_values(item, sensitive:) }
      else sensitive ? [value] : []
      end
    end
  end
end
