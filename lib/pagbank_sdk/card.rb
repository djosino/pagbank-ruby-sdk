# frozen_string_literal: true

require 'pagbank_sdk/errors'

module PagBankSDK
  module Card
    # Digits only, left padded to 3; 4-digit codes (Amex) are kept. Always a String:
    # `to_i` would drop leading zeros. The value is never put in the error.
    def self.security_code(raw)
      digits = raw.to_s.scrub.gsub(/[^0-9]/, '')
      raise InvalidInput, 'security_code has no digits' if digits.empty?

      digits.rjust(3, '0')
    end
  end
end
