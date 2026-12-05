# frozen_string_literal: true

require 'net/http'
require 'openssl'
require 'timeout'
require 'uri'
require 'pagbank_sdk/errors'

module PagBankSDK
  # The only place that opens a connection. One connection per request, TLS always
  # verified, no redirects and no retries.
  class Http
    REQUESTS = {
      'GET' => Net::HTTP::Get,
      'POST' => Net::HTTP::Post,
      'PUT' => Net::HTTP::Put,
    }.freeze

    def initialize(timeouts)
      @timeouts = timeouts
    end

    def call(method, url, headers:, body: nil)
      uri = URI.parse(url)
      request = REQUESTS.fetch(method).new(uri)
      headers.each { |name, value| request[name] = value }
      request.body = body if body
      perform(uri, request)
    end

    private

    # `cause: nil` because the original exception may quote the URL, query included.
    # Anything that fails once the request has started leaves its outcome unknown.
    def perform(uri, request)
      connection(uri).start { |http| http.request(request) }
    rescue StandardError => e
      raise NetworkError.new(
        "network error (#{e.class.name})", timeout: e.is_a?(Timeout::Error)
      ), cause: nil
    end

    def connection(uri)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.verify_mode = OpenSSL::SSL::VERIFY_PEER
      # net/http repeats GET and PUT once by default; PUT cancels and changes cards.
      http.max_retries = 0
      @timeouts.each { |name, value| http.public_send("#{name}=", value) }
      http
    end
  end
end
