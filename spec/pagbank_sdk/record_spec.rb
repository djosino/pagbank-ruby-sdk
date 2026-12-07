# frozen_string_literal: true

# Shapes from https://developer.pagbank.com.br/reference/objeto-assinante,
# objeto-assinatura, listar-pagamento-da-fatura and criar-estorno-de-pagamento,
# with synthetic data.
require 'pp'

RSpec.describe PagBankSDK::Record do
  customer = {
    'id' => 'CUST_00001', 'reference_id' => 'ex-00001', 'name' => 'Fulano de Teste',
    'email' => 'fulano@example.test', 'tax_id' => '12345678909',
    'birth_date' => '1990-12-30',
    'phones' => [{ 'area' => '11', 'number' => '900000000' }],
    'address' => { 'street' => 'Rua Ficticia' }
  }
  amount = { 'value' => 1000, 'currency' => 'BRL' }
  created_at = '2022-06-09T10:28:20.525781-03:00'

  {
    PagBankSDK::Plan => [
      { 'id' => 'PLAN_1', 'reference_id' => 'plano-1', 'status' => 'INACTIVE',
        'amount' => amount },
      { id: 'PLAN_1', reference_id: 'plano-1', status: 'INACTIVE', amount_cents: 1000 },
    ],
    PagBankSDK::Customer => [customer, customer.transform_keys(&:to_sym)],
    PagBankSDK::Subscription => [
      { 'id' => 'SUBS_1', 'reference_id' => 'ref', 'status' => 'OVERDUE',
        'customer' => { 'id' => 'CUST_1' }, 'next_invoice_at' => '2022-10-01',
        'created_at' => created_at },
      { id: 'SUBS_1', reference_id: 'ref', status: 'OVERDUE', customer_id: 'CUST_1',
        next_invoice_at: '2022-10-01', created_at: },
    ],
    PagBankSDK::Invoice => [
      { 'id' => 'INVO_1', 'status' => 'PAID', 'amount' => amount, 'occurrence' => 2,
        'created_at' => created_at },
      { id: 'INVO_1', status: 'PAID', amount_cents: 1000, occurrence: 2, created_at: },
    ],
    PagBankSDK::Payment => [
      { 'id' => 'PAYM_1', 'status' => 'DENIED',
        'invoice' => { 'id' => 'INVO_1', 'amount' => amount },
        'created_at' => created_at },
      { id: 'PAYM_1', status: 'DENIED', invoice_id: 'INVO_1', amount_cents: 1000,
        created_at: },
    ],
    PagBankSDK::Refund => [
      { 'id' => 'REFU_1', 'status' => 'SUCCESS', 'amount' => amount,
        'created_at' => created_at },
      { id: 'REFU_1', status: 'SUCCESS', amount_cents: 1000, created_at: },
    ],
  }.each do |klass, (data, readers)|
    describe klass.name do
      it 'reads its fields and keeps the raw Hash' do
        record = klass.new(data)

        expect(readers.to_h { |name, _| [name, record.public_send(name)] }).to eq(readers)
        expect(record.to_h).to eq(data)
      end

      it 'reads nil for absent fields and unexpected shapes' do
        broken = { 'customer' => 'x', 'invoice' => [], 'amount' => 10 }

        [{}, broken, nil, 'x', []].each do |input|
          record = klass.new(input)

          expect(readers.keys.map { |name| record.public_send(name) }).to all(be_nil)
        end
      end

      it 'shows only id and status when inspected' do
        record = klass.new(data)
        expected = "#<#{klass.name} id=#{data['id'].inspect}"
        expected += " status=#{data['status'].inspect}" if readers.key?(:status)

        expect(record.inspect).to eq("#{expected}>")
        expect(record.pretty_inspect).to eq("#{expected}>\n")
      end
    end
  end

  it 'never shows card data kept in the raw Hash' do
    data = { 'id' => 'SUBS_1',
             'payment_method' => [{ 'card' => { 'token' => 'TOKE_1' } }] }

    expect([PagBankSDK::Subscription.new(data)].inspect).not_to include('TOKE_1')
  end
end
