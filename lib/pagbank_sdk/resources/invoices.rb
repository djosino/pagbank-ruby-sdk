# frozen_string_literal: true

require 'pagbank_sdk/pagination'
require 'pagbank_sdk/records/payment'
require 'pagbank_sdk/resources/base'

module PagBankSDK
  module Resources
    # Which payment counts, and what to keep of the others, is up to the application.
    class Invoices < Base
      # Every payment of one invoice, or IncompleteListing. One request: the page
      # documents no pagination, so no `offset` nor `limit` is sent.
      # https://developer.pagbank.com.br/reference/listar-pagamento-da-fatura
      def payments(id, context: {})
        body = @client.request(
          service: 'invoices.payments', method: 'GET',
          endpoint: '/invoices/{id}/payments', params: { id: }, context:
        )
        Pagination.new('payments').single_page(body).map { |item| Payment.new(item) }
      end
    end
  end
end
