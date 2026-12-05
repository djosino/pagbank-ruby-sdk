# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/webhooks-assinaturas
RSpec.describe PagBankSDK::Webhook do
  def payload(event: 'subscription.initial', status: 'ACTIVE', payments: ['APPROVED'])
    {
      'env' => 'qa',
      'event' => event,
      'id' => 'top-level-id',
      'resource' => {
        'id' => 'SUBS_00000000-0000-0000-0000-000000000000',
        'reference_id' => 'subscription-g',
        'status' => status,
        'customer' => {
          'id' => 'CUST_00000000-0000-0000-0000-000000000000',
          'name' => 'Fulano de Teste',
        },
        'current_invoice' => {
          'payments' => payments.map { |item| { 'status' => item } },
        },
      },
    }
  end

  describe '.parse' do
    it 'reads the envelope from a raw body, binary as Rack delivers it' do
      event = described_class.parse(JSON.generate(payload).b)

      expect(event).to have_attributes(
        event: 'subscription.initial', env: 'qa',
        resource: payload['resource'],
        resource_id: 'SUBS_00000000-0000-0000-0000-000000000000',
        reference_id: 'subscription-g',
        customer_id: 'CUST_00000000-0000-0000-0000-000000000000'
      )
    end

    it 'accepts a parsed Hash and keeps it in to_h' do
      expect(described_class.parse(payload).to_h).to eq(payload)
    end

    it 'shows only event, env and resource_id in inspect' do
      expect(described_class.parse(payload).inspect).to eq(
        '#<PagBankSDK::Webhook::Event event="subscription.initial" env="qa" ' \
        'resource_id="SUBS_00000000-0000-0000-0000-000000000000">',
      )
    end

    ['', '{"name":"Fulano de Teste"', "{\"a\":\"\xff\"}", nil].each do |body|
      it "raises InvalidResponse without quoting #{body.inspect}" do
        expect { described_class.parse(body) }
          .to raise_error(PagBankSDK::InvalidResponse) { |error|
            expect(error.message).to eq('webhook body is not valid JSON')
            expect(error.cause).to be_nil
          }
      end
    end

    [
      '[]', '"text"', 'null', '{}', '{"resource":"x","event":1,"env":{}}',
      '{"resource":{"id":{"name":"x"},"reference_id":1,"customer":[]}}'
    ].each do |body|
      it "reads nil fields from #{body}" do
        event = described_class.parse(body)

        expect(event).to have_attributes(
          event: nil, env: nil, resource_id: nil, reference_id: nil, customer_id: nil,
        )
        expect(event.initial_payment_approved?).to be(false)
      end
    end

    it 'does not treat an unknown event as an error' do
      expect(described_class.parse(payload(event: 'x.new')).event).to eq('x.new')
    end
  end

  describe '#initial_payment_approved?' do
    def approved?(**)
      described_class.parse(payload(**)).initial_payment_approved?
    end

    it 'is true for ACTIVE with an approved payment among others' do
      expect(approved?(payments: %w[DENIED APPROVED])).to be(true)
    end

    it 'is false for the denied first charge (D-5)' do
      expect(approved?(status: 'OVERDUE', payments: ['DENIED'])).to be(false)
    end

    it 'needs both the status and the payment' do
      expect(approved?(status: 'OVERDUE')).to be(false)
      expect(approved?(payments: ['DENIED'])).to be(false)
      expect(approved?(payments: [])).to be(false)
    end

    it 'is false for another event' do
      expect(approved?(event: 'subscription.recurrence')).to be(false)
    end

    [nil, 'x', { 'payments' => 'APPROVED' }, { 'payments' => ['APPROVED'] }]
      .each do |invoice|
        it "is false for current_invoice #{invoice.inspect}" do
          body = payload
          body['resource']['current_invoice'] = invoice

          expect(described_class.parse(body).initial_payment_approved?).to be(false)
        end
      end
  end

  describe 'Events' do
    it 'lists the documented names' do
      expect(PagBankSDK::Webhook::Events::ALL).to eq(
        %w[
          plan.created plan.updated plan.activated plan.inactivated
          coupon.created coupon.activated coupon.inactivated
          customer.created customer.updated customer.billing_info.updated
          subscription.initial subscription.updated subscription.activated
          subscription.suspended subscription.recurrence subscription.expired
          subscription.canceled subscription.migrated
          refund.created
        ],
      )
      expect(PagBankSDK::Webhook::Events::CUSTOMER_BILLING_INFO_UPDATED)
        .to eq('customer.billing_info.updated')
    end
  end
end
