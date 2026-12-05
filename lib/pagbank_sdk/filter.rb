# frozen_string_literal: true

require 'uri'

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
    # Shorter values would blank unrelated text. The CVV and the search term are the
    # exceptions below.
    MINIMUM_SECRET = 4
    # Erased whatever their length.
    CVV_KEYS = %w[security_code cvv cvc].freeze
    # A search term made only of what a CPF or CNPJ is written with.
    DOCUMENT = %r{\A[\d./ -]+\z}
    # By number of digits: CPF and CNPJ.
    DOCUMENT_MASKS = {
      11 => [/(...)(...)(...)(..)/, '\1.\2.\3-\4'],
      14 => [/(..)(...)(...)(....)(..)/, '\1.\2.\3/\4-\5'],
    }.freeze

    def self.sensitive_key?(key)
      name = key.to_s.downcase
      EXACT_KEYS.include?(name) || PARTIAL_KEYS.any? { |part| name.include?(part) }
    end

    # `secrets` are literal values that must not survive even if the API echoes them
    # under another key: the token and the sensitive request fields. `terms` are search
    # terms, erased whatever their length and case.
    def initialize(secrets: [], terms: [], request: nil)
      found = secrets + sensitive_values(request)
      @secrets = found.map(&:to_s).select { |value| value.length >= MINIMUM_SECRET }
                      .uniq.sort_by { |value| -value.length }
      prepare_patterns(cvv_values(request).uniq, forms_of(terms))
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

    # Terms come after the other secrets, so that they never split one of those.
    def prepare_patterns(cvvs, terms)
      # Compared with JSON numbers, which may have lost leading zeros.
      @numbers = (cvvs + terms).filter_map { |item| Integer(item, 10, exception: false) }
      # The CVV is not erased inside a longer number, so that amounts and ids survive.
      @patterns = @secrets + terms.flat_map { |term| term_patterns(term) } +
                  cvvs.map { |cvv| /(?<!\d)#{Regexp.escape(cvv)}(?!\d)/ }
    end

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
      secret = @secrets.include?(value.to_s) || @numbers.include?(value)
      secret ? MASK : value
    end

    def scrub(string)
      @patterns.reduce(string.scrub) { |result, secret| result.gsub(secret, MASK) }
    end

    def forms_of(terms)
      terms.flat_map { |term| term_forms(term.to_s) }
    end

    # As given; without the surrounding spaces, which HTTP drops from a header value;
    # and, for a CPF or CNPJ, with and without punctuation.
    def term_forms(term)
      trimmed = term.strip
      [term, trimmed, *document_forms(trimmed)].reject(&:empty?).uniq
    end

    def document_forms(term)
      return [] unless term.match?(DOCUMENT)

      digits = term.delete('^0-9')
      pattern, mask = DOCUMENT_MASKS[digits.length]
      pattern ? [digits, digits.sub(pattern, mask)] : []
    end

    # Also URL encoded, as a link in the response would repeat the query string. A
    # short term is only erased as a whole word, so that other words survive.
    def term_patterns(term)
      forms = [term, URI.encode_www_form_component(term), URI.encode_uri_component(term)]
      forms.uniq.map do |form|
        escaped = Regexp.escape(form)
        next Regexp.new(escaped, Regexp::IGNORECASE) if term.length >= MINIMUM_SECRET

        Regexp.new("(?<![[:alnum:]])#{escaped}(?![[:alnum:]])", Regexp::IGNORECASE)
      end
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
