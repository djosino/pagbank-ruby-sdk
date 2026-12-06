# frozen_string_literal: true

require 'pagbank_sdk/configuration'
require 'pagbank_sdk/resources/customers'
require 'pagbank_sdk/resources/invoices'
require 'pagbank_sdk/resources/payments'
require 'pagbank_sdk/resources/plans'
require 'pagbank_sdk/resources/public_keys'
require 'pagbank_sdk/resources/subscriptions'
require 'pagbank_sdk/transport'

module PagBankSDK
  # Entry point for the recurring payments API. Holds no mutable state, so one instance
  # may be shared between threads.
  class Client
    attr_reader :base_url, :idempotency_namespace

    # The sandbox took 3 to 10 s to answer a write, and a client that gives up first
    # turns a success into an unknown outcome (issue #52): hence 30 s, not net/http's 60.
    DEFAULT_READ_TIMEOUT = 30

    def initialize(token:, environment: nil, base_url: nil, idempotency_namespace: nil,
      open_timeout: 5, read_timeout: DEFAULT_READ_TIMEOUT, write_timeout: 10, logger: nil,
      on_request: nil)
      @base_url = Configuration.resolve_base_url(
        environment:, base_url:, hosts: Configuration::SUBSCRIPTION_HOSTS,
      )
      configuration = Configuration.new(
        token:, base_url: @base_url, idempotency_namespace:, logger:, on_request:,
        open_timeout:, read_timeout:, write_timeout:
      )
      @idempotency_namespace = configuration.idempotency_namespace
      @transport = Transport.new(configuration)
      freeze
    end

    def plans
      Resources::Plans.new(self)
    end

    def customers
      Resources::Customers.new(self)
    end

    def public_keys
      Resources::PublicKeys.new(self)
    end

    def subscriptions
      Resources::Subscriptions.new(self)
    end

    def invoices
      Resources::Invoices.new(self)
    end

    def payments
      Resources::Payments.new(self)
    end

    # Used by the resource classes; every HTTP call goes through here.
    # See Transport#call for the arguments.
    def request(**)
      @transport.call(**)
    end

    def inspect
      "#<#{self.class.name} base_url=#{base_url.inspect}>"
    end
  end
end
