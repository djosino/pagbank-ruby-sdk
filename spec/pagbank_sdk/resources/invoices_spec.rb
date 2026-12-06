# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/listar-pagamento-da-fatura
RSpec.describe PagBankSDK::Resources::Invoices do
  let(:id) { 'INVO_00000000-0000-0000-0000-000000000000' }
  let(:url) { "#{ClientHelpers::BASE}/invoices/#{id}/payments" }

  def payments(body, status: 200)
    stub_request(:get, url).to_return(status:, body:)
    build_client.invoices.payments(id)
  end

  it 'makes one request without offset or limit and returns the payments' do
    body = '{"result_set":{"total":1},"payments":[{"id":"PAYM_1","status":"DENIED",' \
           '"invoice":{"id":"INVO_1","amount":{"value":1000,"currency":"BRL"}}}]}'

    list = payments(body)

    expect(list.first).to have_attributes(
      id: 'PAYM_1', status: 'DENIED', invoice_id: 'INVO_1', amount_cents: 1000,
    )
    # WebMock matches the query exactly: any parameter would miss the stub.
    expect(a_request(:get, url)).to have_been_made.once
    expect(entries.last).to include(
      service: 'invoices.payments', endpoint: '/invoices/{id}/payments',
    )
  end

  it 'accepts an empty list with total zero' do
    expect(payments('{"result_set":{"total":0},"payments":[]}')).to eq([])
  end

  {
    'no total' => '{"payments":[{"id":"PAYM_1"}]}',
    'a total above the items' => '{"result_set":{"total":2},"payments":[{"id":"A"}]}',
    'repeated ids under the total' =>
      '{"result_set":{"total":2},"payments":[{"id":"A"},{"id":"A"}]}',
    'an unreadable total' => '{"result_set":{"total":"1"},"payments":[{"id":"A"}]}',
    'no payments key' => '{"result_set":{"total":0}}',
    'an item without id' => '{"result_set":{"total":1},"payments":[{}]}',
  }.each do |reason, body|
    it "raises IncompleteListing for #{reason}" do
      expect { payments(body) }.to raise_error(PagBankSDK::IncompleteListing)
    end
  end

  it 'raises the typed error of a failure' do
    expect { payments('', status: 500) }.to raise_error(PagBankSDK::ServerError)
  end
end
