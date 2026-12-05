# frozen_string_literal: true

require 'pagbank_sdk/record'

module PagBankSDK
  # https://developer.pagbank.com.br/reference/objeto-assinante
  class Customer < Record
    field :id
    field :reference_id
    field :name
    field :email
    field :tax_id
    field :phones
    field :birth_date
    field :address
  end
end
