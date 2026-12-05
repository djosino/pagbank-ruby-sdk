# frozen_string_literal: true

require 'pagbank_sdk/record'

module PagBankSDK
  # https://developer.pagbank.com.br/reference/objeto-assinatura
  class Subscription < Record
    field :id
    field :reference_id
    field :status
    field :customer_id, 'customer', 'id'
    field :next_invoice_at
    field :created_at
  end
end
