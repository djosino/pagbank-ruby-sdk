# frozen_string_literal: true

RSpec.describe 'on_request and the sensitive data filter' do # rubocop:disable RSpec/DescribeClass
  let(:base) { ClientHelpers::BASE }
  # One distinct marker per field of docs/ESPECIFICACAO.md §9.
  let(:sensitive) do
    keys = %w[
      encrypted security_code number cvv cvc token first_digits last_digits exp_month
      exp_year holder access_token challenge password secret tax_id cpf email name
      phones birth_date address card_number Encrypted_Card api_key passwd salt
      certificate otp ssn
    ]
    keys.to_h { |key| [key, "leak-#{key}"] }
  end
  let(:document) do
    { 'reference_id' => 'ref-1', 'billing_info' => [{ 'card' => sensitive }],
      'phones' => [{ 'number' => 'leak-nested' }] }
  end

  it 'delivers one entry with everything the consumer needs' do
    stub_request(:post, "#{base}/customers")
      .to_return(status: 201, body: '{"id":"CUST_1","email":"a@example.test"}')
    context = { order: 7 }

    create_customer(build_client, idempotency_key: 'abc123', context:)

    expect(entries).to eq([{
      service: 'customers.create', method: 'POST', endpoint: '/customers',
      path: '/customers', request_payload: { 'name' => '[FILTERED]' },
      response_status: 201,
      response_body: { 'id' => 'CUST_1', 'email' => '[FILTERED]' },
      error_message: nil, idempotency_key: 'abc123', context:
    }])
  end

  it 'masks every sensitive field at any depth, in request, response and error' do
    stub_request(:post, "#{base}/customers")
      .to_return(status: 400, body: { data: [document] }.to_json)

    error = capture_error { create_customer(build_client, payload: document) }
    delivered = [entries, error.body, error.message, error.errors].to_s

    expect(delivered).not_to include('leak-')
    expect(delivered).to include('ref-1')
  end

  it 'masks a sensitive number the response repeats under another key' do
    stub_request(:post, "#{base}/customers")
      .to_return(body: '{"id":"CUST_1","echo":999999999,"amount":1999999999}')

    create_customer(build_client, payload: { phones: [{ number: 999_999_999 }] })

    expect(entries.first[:response_body]).to eq(
      'id' => 'CUST_1', 'echo' => '[FILTERED]', 'amount' => 1_999_999_999,
    )
  end

  it 'does not touch what the caller sent or receives' do
    stub_request(:post, "#{base}/customers")
      .to_return(body: '{"id":"CUST_1","email":"a@example.test"}')
    payload = { name: 'Fulano de Teste' }

    response = create_customer(build_client, payload:)

    expect(payload).to eq(name: 'Fulano de Teste')
    expect(response['email']).to eq('a@example.test')
    expect(a_request(:post, "#{base}/customers")
      .with(body: '{"name":"Fulano de Teste"}')).to have_been_made
  end

  it 'reports an array payload' do
    stub_request(:put, "#{base}/customers").to_return(status: 204)

    build_client.request(service: 'customers.update_billing_info', method: 'PUT',
      endpoint: '/customers', payload: [{ card: { encrypted: 'x' } }], expect: :any)

    expect(entries.first[:request_payload]).to eq(
      [{ 'card' => { 'encrypted' => '[FILTERED]' } }],
    )
  end

  it 'is called once on a network failure' do
    stub_request(:post, "#{base}/customers").to_timeout

    expect { create_customer }.to raise_error(PagBankSDK::NetworkError)
    expect(entries.size).to eq(1)
    expect(entries.first).to include(
      response_status: nil, response_body: nil, error_message: /\Anetwork error/,
    )
  end

  it 'is called once with the message of an HTTP failure' do
    stub_request(:post, "#{base}/customers").to_return(status: 500, body: 'oops')

    expect { create_customer }.to raise_error(PagBankSDK::ServerError)
    expect(entries.size).to eq(1)
    expect(entries.first).to include(
      response_status: 500, response_body: '[não JSON: 4 bytes]',
      error_message: 'PagBank request failed (HTTP 500)'
    )
  end

  %i[query headers].each do |place|
    it "never records the search term sent in the #{place}" do
      stub_request(:get, /customers/).to_return(
        status: 400,
        body: '{"error_messages":[{"description":"bad term Fulano Sobrenome"}]}',
      )

      error = capture_error do
        build_client.request(service: 'customers.search', method: 'GET',
          endpoint: '/customers', place => { q: 'Fulano Sobrenome' })
      end

      expect([entries, error.message].to_s).not_to include('Sobrenome')
      expect(entries.first).to include(endpoint: '/customers', path: '/customers')
    end
  end

  it 'never delivers the /oauth2/token response body' do
    stub_request(:post, "#{base}/oauth2/token")
      .to_return(status: 400, body: '{"anything":"leak-value"}')

    error = capture_error do
      build_client.request(service: 'connect.challenge', method: 'POST',
        endpoint: '/oauth2/token', payload: { grant_type: 'challenge' })
    end

    expect(error.body).to be_nil
    expect(entries.first[:response_body]).to be_nil
    expect([entries, error.message].to_s).not_to include('leak-value')
  end

  describe 'a failing hook' do
    let(:logger) { double(warn: nil) }
    let(:client) do
      build_client(logger:, on_request: ->(_) { raise ArgumentError, 'leak-hook' })
    end

    before do
      stub_request(:post, "#{base}/customers").to_return(body: '{"id":"CUST_1"}')
    end

    it 'warns and keeps the result' do
      expect(create_customer(client)).to eq('id' => 'CUST_1')
      expect(logger).to have_received(:warn)
        .with('PagBankSDK on_request hook failed (ArgumentError)')
    end

    it 'keeps the result when the logger fails too' do
      allow(logger).to receive(:warn).and_raise(IOError)

      expect(create_customer(client)).to eq('id' => 'CUST_1')
    end

    it 'works without a logger' do
      silent = build_client(on_request: ->(_) { raise 'boom' })

      expect(create_customer(silent)).to eq('id' => 'CUST_1')
    end
  end

  it 'works without a hook' do
    stub_request(:post, "#{base}/customers").to_return(body: '{"id":"CUST_1"}')

    expect(create_customer(build_client(on_request: nil))).to eq('id' => 'CUST_1')
  end

  describe 'an echoed CVV' do
    def refuse(sent, echoed)
      stub_request(:post, "#{ClientHelpers::BASE}/customers")
        .to_return(status: 400, body: JSON.generate(echoed))

      capture_error do
        create_customer(payload: { card: { security_code: sent } })
      end
    end

    [%w[047 047], ['047', 47], [47, '047'], %w[047 47],
     %w[1234 1234]].each do |sent, back|
      it "erases #{sent.inspect} repeated as #{back.inspect} under another key" do
        refuse(sent, { other: back, nested: [{ other: back }] })

        expect(entries.last[:response_body]).to eq(
          'other' => '[FILTERED]', 'nested' => [{ 'other' => '[FILTERED]' }],
        )
      end
    end

    it 'erases it whatever the case of the key that sent it' do
      stub_request(:post, "#{ClientHelpers::BASE}/customers")
        .to_return(status: 400, body: '{"other":"987"}')

      capture_error { create_customer(payload: { card: { Security_Code: '987' } }) }

      expect(entries.last[:response_body]).to eq('other' => '[FILTERED]')
    end

    it 'erases it from error texts, the message and the body' do
      error = refuse('047', {
        error_messages: [{ code: '047', description: 'cvv047 invalid (047).',
                           parameter_name: 'x.047' }],
      })

      shown = [error.message, error.body, error.errors, entries.last].map(&:inspect)
      expect(shown.join).not_to include('047')
    end

    it 'keeps longer numbers that only contain its digits' do
      refuse('047', { amount: 10_470, reference: '20470' })

      expect(entries.last[:response_body])
        .to eq('amount' => 10_470, 'reference' => '20470')
    end
  end
end
