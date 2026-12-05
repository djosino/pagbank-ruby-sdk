# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/criar-assinante
# https://developer.pagbank.com.br/reference/alterar-dados-de-pagamento-do-assinante
RSpec.describe PagBankSDK::Resources::Customers do
  let(:id) { 'CUST_00000000-0000-0000-0000-000000000000' }
  let(:fixture) { File.read(RepoRoot.fixture('customer.json')) }
  let(:client) do
    build_client(idempotency_namespace: '00000000-1111-4222-8333-444444444444')
  end
  let(:cvv) { PagBankSDK::Card.security_code('47') }
  let(:items) do
    [{ type: 'CREDIT_CARD',
       card: { encrypted: 'blob-ficticio', security_code: cvv } }]
  end
  let(:items_json) do
    '[{"type":"CREDIT_CARD",' \
      '"card":{"encrypted":"blob-ficticio","security_code":"047"}}]'
  end

  # The documented 400 example.
  let(:refusal) do
    '{"error_messages":[{"error":"invalid_parameter",' \
      '"description":"blob-ficticio recusado",' \
      '"parameter_name":"address.postal_code"}]}'
  end

  def expect_no_card_data
    expect(entries).not_to be_empty
    expect(entries.inspect).not_to include('blob-ficticio')
    expect(entries.inspect).not_to include('047')
  end

  describe 'security_code' do
    invalid_codes = [47, 123, '47', '12345', '12a', ' 123', "123\n", '', nil]

    # Its fields only show once serialized.
    let(:wrapper) do
      Struct.new(:data) do
        def to_json(*args) = data.to_json(*args)
      end
    end

    def card_with(code)
      [{ type: 'CREDIT_CARD',
         card: { encrypted: 'blob-ficticio', security_code: code } }]
    end

    def writes(items)
      [
        -> { client.customers.create({ billing_info: items }, idempotency_key: 'a1') },
        -> { client.customers.update_billing_info(id, items, idempotency_key: 'a1') },
      ]
    end

    invalid_codes.each do |code|
      it "refuses #{code.inspect} before any request, without quoting it" do
        writes(card_with(code)).each do |write|
          expect(&write).to raise_error(PagBankSDK::InvalidInput) { |error|
            expect(error.message)
              .to eq('security_code must be a String of 3 or 4 digits')
          }
        end
        expect(a_request(:any, //)).not_to have_been_made
      end
    end

    it 'checks String keys too' do
      items = [{ 'card' => { 'security_code' => 123 } }]

      writes(items).each do |write|
        expect(&write).to raise_error(PagBankSDK::InvalidInput)
      end
      writes_with_string_root = lambda {
        client.customers.create({ 'billing_info' => items }, idempotency_key: 'a1')
      }
      expect(&writes_with_string_root).to raise_error(PagBankSDK::InvalidInput)
    end

    it 'checks what is sent, not only the Ruby objects given' do
      card = { security_code: 47 }

      [[wrapper.new({ card: })], [{ card: wrapper.new(card) }]].each do |items|
        writes(items).each do |write|
          expect(&write).to raise_error(PagBankSDK::InvalidInput)
        end
      end
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'checks a billing_info given as one Hash' do
      payload = { billing_info: { card: { security_code: 47 } } }

      expect { client.customers.create(payload, idempotency_key: 'a1') }
        .to raise_error(PagBankSDK::InvalidInput)
      expect(a_request(:any, //)).not_to have_been_made
    end

    ['007', '1234', :absent].each do |code|
      it "sends #{code.inspect} as given" do
        card = { encrypted: 'blob-ficticio' }
        card[:security_code] = code unless code == :absent
        stub_request(:any, /customers/).to_return(body: '{"id":"CUST_1"}')

        writes([{ card: }]).each(&:call)

        expect(a_request(:any, /customers/)
          .with { |request| request.body.include?(JSON.generate(card)) })
          .to have_been_made.twice
      end
    end
  end

  describe '#create' do
    let(:url) { "#{ClientHelpers::BASE}/customers" }
    let(:payload) { { name: 'Fulano de Teste', billing_info: items } }

    def create(**)
      client.customers.create(payload, idempotency_key: 'abc123', **)
    end

    it 'posts the payload, keeping security_code a String, and returns a Customer' do
      stub = stub_request(:post, url).with(
        body: "{\"name\":\"Fulano de Teste\",\"billing_info\":#{items_json}}",
        headers: { 'Authorization' => 'Bearer fictitious-token',
                   'Content-Type' => 'application/json', 'idempotency-key' => 'abc123' },
      ).to_return(status: 200, body: fixture)

      customer = create(context: { local_id: 7 })

      expect(customer).to be_a(PagBankSDK::Customer)
      expect(customer).to have_attributes(id:, tax_id: '12345678909')
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(
        service: 'customers.create', endpoint: '/customers',
        idempotency_key: 'abc123', context: { local_id: 7 }
      )
      expect_no_card_data
    end

    it 'derives the key from the parts' do
      vector = '11f6960c986d5787b08f01bc43e38b0d'
      stub = stub_request(:post, url).with(headers: { 'idempotency-key' => vector })
                                     .to_return(body: fixture)

      client.customers.create(payload, idempotency: [1, 'blob-ficticio'])

      expect(stub).to have_been_requested
    end

    it 'requires a key before any request' do
      expect { client.customers.create(payload) }.to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'refuses a payload that is not a Hash' do
      expect { client.customers.create(items, idempotency_key: 'abc') }
        .to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'raises InvalidResponse for a 2xx without id' do
      stub_request(:post, url).to_return(status: 200, body: '{}')

      expect { create }.to raise_error(PagBankSDK::InvalidResponse)
    end

    it 'exposes the refused fields without card data' do
      stub_request(:post, url).to_return(status: 400, body: refusal)

      error = capture_error { create }

      expect(error).to be_a(PagBankSDK::ValidationError)
      expect(error.fields).to eq(['address'])
      expect("#{error.message} #{error.body} #{error.errors}")
        .not_to include('blob-ficticio')
      expect_no_card_data
    end

    it 'keeps card data out of the hook after a timeout' do
      stub = stub_request(:post, url).to_timeout

      expect { create }.to raise_error(PagBankSDK::NetworkError)
      expect(stub).to have_been_requested.once
      expect_no_card_data
    end
  end

  describe '#update_billing_info' do
    let(:url) { "#{ClientHelpers::BASE}/customers/#{id}/billing_info" }

    def update(target = id, body = items, **)
      client.customers.update_billing_info(target, body, idempotency_key: 'abc123', **)
    end

    it 'puts the bare array and returns a Customer' do
      stub = stub_request(:put, url).with(
        body: items_json,
        headers: { 'Authorization' => 'Bearer fictitious-token',
                   'Content-Type' => 'application/json', 'idempotency-key' => 'abc123' },
      ).to_return(status: 200, body: fixture)

      customer = update(context: { local_id: 7 })

      expect(customer).to be_a(PagBankSDK::Customer)
      expect(customer.id).to eq(id)
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(
        service: 'customers.update_billing_info', method: 'PUT',
        endpoint: '/customers/{id}/billing_info',
        path: "/customers/#{id}/billing_info", context: { local_id: 7 }
      )
      expect_no_card_data
    end

    [[200, ''], [200, '{}'], [200, '<html>'], [201, '[]'], [204, '']]
      .each do |status, body|
        it "treats #{status} with #{body.inspect} as success" do
          stub_request(:put, url).to_return(status:, body:)

          expect(update).to be_a(PagBankSDK::Customer).and have_attributes(id: nil)
        end
      end

    it 'requires a key before any request' do
      expect { client.customers.update_billing_info(id, items) }
        .to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    ['', nil, '.', '..'].each do |invalid|
      it "refuses the id #{invalid.inspect} before any request" do
        expect { update(invalid) }.to raise_error(ArgumentError)
        expect(a_request(:any, //)).not_to have_been_made
      end
    end

    it 'encodes the id' do
      stub = stub_request(:put, "#{ClientHelpers::BASE}/customers/a%2Fb/billing_info")
             .to_return(body: '{}')

      update('a/b')

      expect(stub).to have_been_requested
    end

    it 'refuses items that are not an Array' do
      expect { update(id, { billing_info: items }) }.to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'raises the typed error of a refusal' do
      stub_request(:put, url).to_return(status: 400, body: refusal)

      expect { update }.to raise_error(PagBankSDK::ValidationError) { |error|
        expect(error.fields).to eq(['address'])
      }
      expect_no_card_data
    end
  end
end
