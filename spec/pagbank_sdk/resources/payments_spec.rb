# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/criar-estorno-de-pagamento
RSpec.describe PagBankSDK::Resources::Payments do
  let(:id) { 'PAYM_00000000-0000-0000-0000-000000000000' }
  let(:url) { "#{ClientHelpers::BASE}/payments/#{id}/refunds" }
  let(:payload) { { amount: { value: 1000, currency: 'BRL' } } }
  let(:client) do
    build_client(idempotency_namespace: '00000000-1111-4222-8333-444444444444')
  end

  def refund(**)
    client.payments.refund(id, payload, **)
  end

  it 'posts the amount in cents and returns a Refund' do
    stub = stub_request(:post, url)
           .with(body: '{"amount":{"value":1000,"currency":"BRL"}}')
           .to_return(
             status: 200,
             body: '{"id":"REFU_1","status":"SUCCESS","amount":{"value":1000}}',
           )

    result = refund(idempotency_key: 'abc')

    expect(result).to have_attributes(
      id: 'REFU_1', status: 'SUCCESS', amount_cents: 1000,
    )
    expect(stub).to have_been_requested.once
    expect(entries.last).to include(
      service: 'payments.refund', endpoint: '/payments/{id}/refunds',
    )
  end

  it 'sends the same key for the same parts' do
    vector = '727e1f5a3eb55a1aa6b5b73c6f061f9d'
    stub = stub_request(:post, url).with(headers: { 'idempotency-key' => vector })

    2.times { refund(idempotency: ['refund', id]) }

    expect(stub).to have_been_requested.twice
  end

  ['', '{}', 'ok'].each do |body|
    it "succeeds on a 2xx with #{body.inspect}" do
      stub_request(:post, url).to_return(status: 201, body:)

      result = refund(idempotency_key: 'abc')

      expect(result).to be_a(PagBankSDK::Refund)
      expect(result.id).to be_nil
    end
  end

  it 'requires an idempotency key and a Hash' do
    expect { refund }.to raise_error(ArgumentError)
    expect { client.payments.refund(id, nil, idempotency_key: 'abc') }
      .to raise_error(ArgumentError)
    expect(a_request(:any, //)).not_to have_been_made
  end
end
