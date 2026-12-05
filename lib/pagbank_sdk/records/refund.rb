# frozen_string_literal: true

require 'pagbank_sdk/record'

module PagBankSDK
  # https://developer.pagbank.com.br/reference/criar-estorno-de-pagamento
  class Refund < Record
    field :id
    field :status
    field :amount_cents, 'amount', 'value'
    field :created_at
  end
end
