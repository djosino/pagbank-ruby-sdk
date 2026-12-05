# frozen_string_literal: true

require 'pagbank_sdk/record'

module PagBankSDK
  # https://developer.pagbank.com.br/reference/objeto-plano
  class Plan < Record
    field :id
  end
end
