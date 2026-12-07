# frozen_string_literal: true

require 'json'
require 'pagbank_sdk/errors'

module PagBankSDK
  # Turns one HTTP status and body into the parsed value, the loggable copy and, when
  # it applies, the error (docs/ESPECIFICACAO.md §4 and §8).
  class ResponseParser
    Result = Data.define(:value, :loggable, :error)

    STATUS_ERRORS = {
      400 => ValidationError, 406 => ValidationError, 415 => ValidationError,
      401 => Unauthorized, 403 => Unauthorized,
      404 => NotFound,
      409 => Conflict,
      422 => Unprocessable
    }.freeze

    ERROR_KEYS = %w[code error description parameter_name].freeze

    # expect: :json (readable body), a field name (creations) or :any (the operation
    # already happened, so every 2xx is a success).
    # hide_body: the response carries credentials and never leaves the transport.
    # read: see Transport#call.
    def initialize(filter, expect:, hide_body: false, read: nil)
      @filter = filter
      @expect = expect
      @hide_body = hide_body
      @read = read
    end

    def call(status, body)
      value = parse(body)
      loggable = @hide_body ? nil : loggable_body(value, body)
      error = error_for(status, value, loggable)
      return Result.new(value:, loggable:, error:) if error || @read.nil?

      read_result(status, value, loggable)
    end

    private

    # Runs inside the parsing, so that a response the caller cannot use is never
    # logged as a success.
    def read_result(status, value, loggable)
      Result.new(value: @read.call(value), loggable:, error: nil)
    rescue Error => e
      error = e.class.new(e.message, status:, body: loggable)
      Result.new(value: nil, loggable:, error:)
    end

    # Only objects and arrays count: a bare scalar could be anything, secrets included.
    def parse(body)
      text = body.to_s.dup.force_encoding(Encoding::UTF_8)
      return unless text.valid_encoding?

      value = JSON.parse(text)
      value if value.is_a?(Hash) || value.is_a?(Array)
    rescue JSON::ParserError
      nil
    end

    def loggable_body(value, body)
      return @filter.call(value) if value
      return if body.to_s.empty?

      "[não JSON: #{body.bytesize} bytes]"
    end

    def error_for(status, value, loggable)
      if status.between?(200, 299)
        return if readable?(value)

        return build(InvalidResponse, 'unreadable response', status, value, loggable)
      end

      klass = STATUS_ERRORS.fetch(status) { status >= 500 ? ServerError : Error }
      build(klass, 'request failed', status, value, loggable)
    end

    def readable?(value)
      case @expect
      when :any then true
      when :json then !value.nil?
      else value.is_a?(Hash) && !value[@expect].to_s.empty?
      end
    end

    def build(klass, summary, status, value, loggable)
      errors = error_messages(value)
      details = errors.map do |error|
        error.values_at('code', 'parameter_name', 'description').compact.join(' ')
      end
      message = ["PagBank #{summary} (HTTP #{status})", *details].join('; ')
      klass.new(message, status:, body: loggable, errors:)
    end

    def error_messages(value)
      list = value['error_messages'] if value.is_a?(Hash)
      return [] unless list.is_a?(Array)

      list.grep(Hash).map do |item|
        ERROR_KEYS.to_h do |key|
          [key, @filter.text(item[key])]
        end
      end
    end
  end
end
