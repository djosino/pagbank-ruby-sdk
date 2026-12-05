# frozen_string_literal: true

module PagBankSDK
  # Status Strings exactly as the API sends them. A value not listed here is not an error.
  module Status
    module Subscription
      ALL = [
        ACTIVE = 'ACTIVE',
        EXPIRED = 'EXPIRED',
        CANCELED = 'CANCELED',
        SUSPENDED = 'SUSPENDED',
        OVERDUE = 'OVERDUE',
        TRIAL = 'TRIAL',
        PENDING = 'PENDING',
        PENDING_ACTION = 'PENDING_ACTION',
      ].freeze
    end

    # https://developer.pagbank.com.br/reference/listar-faturas-de-assinatura
    module Invoice
      ALL = [
        PAID = 'PAID',
        UNPAID = 'UNPAID',
        WAITING = 'WAITING',
        OVERDUE = 'OVERDUE',
      ].freeze
    end
  end
end
