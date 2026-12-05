# frozen_string_literal: true

require 'pagbank_sdk/record'

module PagBankSDK
  # [ASSUMPTION https://developer.pagbank.com.br/reference/listar-faturas-de-assinatura]
  # The page has no response schema: `occurrence` and `amount` were seen as field names
  # in the sandbox, and `amount.value` follows the other objects (P-5).
  class Invoice < Record
    field :id
    field :status
    field :amount_cents, 'amount', 'value'
    field :occurrence
    field :created_at
  end
end
