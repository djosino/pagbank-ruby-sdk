# frozen_string_literal: true

module PagBankSDK
  # Everything the gem raises about a request. `body` and `errors` arrive already
  # filtered (docs/ESPECIFICACAO.md §8 and §9).
  class Error < StandardError
    attr_reader :status, :body, :errors

    def initialize(message = nil, status: nil, body: nil, errors: [])
      super(message)
      @status = status
      @body = body
      @errors = errors
    end

    # "phones[0].number" and "phones.area" both point at the "phones" field.
    def fields
      errors.filter_map { |error| error['parameter_name']&.to_s&.[](/\A[^.\[]+/) }.uniq
    end
  end

  # No usable HTTP response. After a write, the outcome is unknown.
  class NetworkError < Error
    def initialize(message = nil, timeout: false)
      super(message)
      @timeout = timeout
    end

    def timeout?
      @timeout
    end
  end

  class ValidationError < Error; end
  class Unauthorized < Error; end
  class NotFound < Error; end
  class Conflict < Error; end

  # 422, not on codigos-de-erros-assinaturas. Observed only on POST /subscriptions with
  # an INACTIVE plan (`inactivated_plan`, nothing created; D-11 in
  # docs/PENDENCIAS-PAGBANK.md). Not a ValidationError: no `parameter_name`, no field.
  class Unprocessable < Error; end

  # After a write, the outcome is unknown.
  class ServerError < Error; end

  # A 2xx the gem cannot read. After a creation, it may have taken effect.
  class InvalidResponse < Error; end

  class InvalidInput < Error; end
  class IncompleteListing < Error; end

  # A `create_or_find` cannot tell which existing object is the one asked for: `ids` are
  # the PagBank ids of the objects that already carry the reference_id. Nothing was
  # created.
  class AmbiguousMatch < Error
    attr_reader :ids

    def initialize(message = nil, ids: [])
      super(message)
      @ids = ids.freeze
    end
  end

  # From `subscriptions.create_or_find`.
  class AmbiguousSubscription < AmbiguousMatch; end

  # From `plans.create_or_find`.
  class AmbiguousPlan < AmbiguousMatch; end
end
