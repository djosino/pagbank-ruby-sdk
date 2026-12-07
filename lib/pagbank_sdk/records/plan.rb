# frozen_string_literal: true

require 'pagbank_sdk/record'

module PagBankSDK
  # https://developer.pagbank.com.br/reference/objeto-plano
  # The sandbox returned these fields in the POST /plans answer and in each item of
  # GET /plans (issue #61 measurement, docs/PENDENCIAS-PAGBANK.md).
  class Plan < Record
    field :id
    field :reference_id
    field :status
    field :amount_cents, 'amount', 'value'
  end
end
