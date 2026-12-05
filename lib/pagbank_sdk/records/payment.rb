# frozen_string_literal: true

require 'pagbank_sdk/record'

module PagBankSDK
  # The amount comes inside `invoice`:
  # https://developer.pagbank.com.br/reference/listar-pagamento-da-fatura
  class Payment < Record
    field :id
    field :status
    field :invoice_id, 'invoice', 'id'
    field :amount_cents, 'invoice', 'amount', 'value'
    field :created_at
  end
end
