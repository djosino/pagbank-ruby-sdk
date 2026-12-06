# frozen_string_literal: true

require 'json'
require 'uri'
require 'pagbank_sdk/errors'
require 'pagbank_sdk/filter'
require 'pagbank_sdk/http'
require 'pagbank_sdk/instrumentation'
require 'pagbank_sdk/response_parser'

module PagBankSDK
  # The single path of every request, so that no endpoint escapes the filter or the
  # `on_request` hook.
  class Transport
    # Its response carries the access token and the challenge.
    TOKEN_ENDPOINT = '/oauth2/token'

    def initialize(configuration)
      @configuration = configuration
      @http = Http.new(configuration.timeouts)
      @instrumentation =
        Instrumentation.new(configuration.on_request, configuration.logger)
    end

    # service:  "resource.method", for the hook
    # endpoint: path template, such as "/subscriptions/{id}/cancel"
    # params:   values of the template placeholders
    # expect:   see ResponseParser
    # check:    receives the payload as it will be sent and raises to refuse it
    # read:     receives the body of a successful response and returns the value; a
    #           PagBankSDK::Error raised there gets the status and reaches the hook
    # terms:    search terms as the caller typed them, erased like the `q` that was sent
    #           (the two differ when the caller's term was changed before sending)
    #
    # Returns the parsed body (nil when `expect: :any` and there is nothing to read),
    # or what `read` returned.
    def call(service:, method:, endpoint:, params: {}, query: {}, headers: {},
      payload: nil, idempotency_key: nil, expect: :json, context: {}, check: nil,
      read: nil, terms: [])
      path = expand(endpoint, params)
      body, sent = encode(payload)
      check&.call(sent)
      filter = build_filter(sent, query, headers, terms)
      entry = { service:, method:, endpoint:, path:, request_payload: filter.call(sent),
                response_status: nil, response_body: nil, error_message: nil,
                idempotency_key:, context: }
      parser = ResponseParser.new(filter, expect:, read:,
        hide_body: endpoint == TOKEN_ENDPOINT)
      perform(entry, url(path, query), request_headers(headers, body, idempotency_key),
        body, parser)
    end

    def inspect
      "#<#{self.class.name} base_url=#{@configuration.base_url.inspect}>"
    end

    private

    def perform(entry, url, headers, body, parser)
      response = @http.call(entry[:method], url, headers:, body:)
      status = response.code.to_i
      result = parser.call(status, response.body)
      notify(entry, response_status: status, response_body: result.loggable,
        error_message: result.error&.message)
      raise result.error, cause: nil if result.error

      result.value
    rescue NetworkError => e
      notify(entry, error_message: e.message)
      raise
    end

    def notify(entry, **outcome)
      @instrumentation.notify(entry.merge(outcome))
    end

    def expand(endpoint, params)
      endpoint.gsub(/\{(\w+)\}/) do
        value = params.fetch(Regexp.last_match(1).to_sym).to_s
        # "." and ".." would change which resource the path points at.
        raise ArgumentError, 'path id is empty or invalid' if ['', '.',
                                                               '..'].include?(value)

        URI.encode_uri_component(value)
      end
    end

    # Returns the body and what it holds once read back. Both the generator and the
    # parser errors quote the payload, so neither is chained.
    def encode(payload)
      return if payload.nil?
      raise ArgumentError, 'payload must be a Hash or an Array' unless
        payload.is_a?(Hash) || payload.is_a?(Array)

      body = JSON.generate(payload)
      [body, JSON.parse(body)]
    rescue JSON::GeneratorError, JSON::ParserError, EncodingError
      raise InvalidInput.new('payload cannot be encoded as JSON'), cause: nil
    end

    def build_filter(sent, query, headers, typed_terms)
      # `q` is the subscriber search term; it is erased wherever it is sent.
      terms = [query, headers].flat_map { |hash| hash.transform_keys(&:to_s)['q'] }
      terms += typed_terms
      # Such as X_CLIENT_SECRET: the API may echo it in an error.
      private_headers = headers.select { |name, _| Filter.sensitive_key?(name) }.values
      secrets = [@configuration.token, *private_headers]
      Filter.new(secrets:, terms: terms.compact, request: sent)
    end

    def url(path, query)
      pairs = query.compact
      suffix = pairs.empty? ? '' : "?#{URI.encode_www_form(pairs)}"
      "#{@configuration.base_url}#{path}#{suffix}"
    end

    def request_headers(extra, body, idempotency_key)
      headers = extra.transform_keys(&:to_s).merge(
        'Authorization' => "Bearer #{@configuration.token}",
        'Accept' => 'application/json',
      )
      headers['Content-Type'] = 'application/json' if body
      # The sandbox rejects the documented x-idempotency-key (D-1).
      headers['idempotency-key'] = idempotency_key if idempotency_key
      headers
    end
  end
end
