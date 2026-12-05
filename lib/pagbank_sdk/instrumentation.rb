# frozen_string_literal: true

module PagBankSDK
  # Calls the consumer's `on_request` hook. Nothing raised there may reach the caller:
  # the request already happened.
  class Instrumentation
    def initialize(hook, logger)
      @hook = hook
      @logger = logger
    end

    def notify(entry)
      @hook&.call(entry)
    rescue StandardError => e
      warn_failure(e)
    end

    private

    # Only the class name: the message may quote data the hook was handling.
    def warn_failure(error)
      @logger&.warn("PagBankSDK on_request hook failed (#{error.class.name})")
    rescue StandardError
      nil
    end
  end
end
