# frozen_string_literal: true

RSpec.describe PagBankSDK::Transport do
  let(:base) { ClientHelpers::BASE }
  let(:client) { build_client }

  it 'sends the headers and the payload with the API names' do
    stub = stub_request(:post, "#{base}/customers").with(
      body: '{"name":"Fulano de Teste"}',
      headers: {
        'Authorization' => 'Bearer fictitious-token', 'Accept' => 'application/json',
        'Content-Type' => 'application/json', 'idempotency-key' => 'abc123'
      },
    ).to_return(status: 201, body: '{"id":"CUST_1"}')

    expect(create_customer(client, idempotency_key: 'abc123')).to eq('id' => 'CUST_1')
    expect(stub).to have_been_requested.once
  end

  it 'sends no Content-Type of JSON and no idempotency key on a GET' do
    stub_request(:get, "#{base}/customers?offset=0&limit=100").to_return(body: '{}')

    client.request(service: 'customers.each', method: 'GET', endpoint: '/customers',
      query: { offset: 0, limit: 100, q: nil })

    expect(WebMock).to(have_requested(:get, /customers/).with do |request|
      request.headers['Content-Type'] != 'application/json' &&
        !request.headers.key?('Idempotency-Key')
    end)
  end

  it 'encodes path ids' do
    stub = stub_request(:get, "#{base}/subscriptions/a%2Fb%3Fc%20d").to_return(body: '{}')

    client.request(service: 'subscriptions.find', method: 'GET',
      endpoint: '/subscriptions/{id}', params: { id: 'a/b?c d' })

    expect(stub).to have_been_requested
    expect(entries.last).to include(
      endpoint: '/subscriptions/{id}', path: '/subscriptions/a%2Fb%3Fc%20d',
    )
  end

  [nil, '', '.', '..'].each do |id|
    it "rejects the path id #{id.inspect} before any request" do
      expect do
        client.request(service: 'subscriptions.find', method: 'GET',
          endpoint: '/subscriptions/{id}', params: { id: })
      end.to raise_error(ArgumentError)
      expect(a_request(:any, /pagseguro/)).not_to have_been_made
    end
  end

  it 'rejects a payload that is not a Hash or an Array' do
    expect { create_customer(client, payload: '{"a":1}') }.to raise_error(ArgumentError)
  end

  it 'rejects an unencodable payload without quoting it' do
    error = capture_error { create_customer(client, payload: { x: "segredo\xff" }) }

    expect(error).to be_a(PagBankSDK::InvalidInput)
    expect(error.message).to eq('payload cannot be encoded as JSON')
    expect(error.cause).to be_nil
  end

  # The parser error would quote the rest of the payload, card data included.
  it 'does not quote a payload whose own to_json is broken' do
    broken = Object.new
    def broken.to_json(*) = '{"security_code":"987" oops}'

    error = capture_error { create_customer(client, payload: { x: broken }) }

    expect(error).to be_a(PagBankSDK::InvalidInput)
    expect(error.message).to eq('payload cannot be encoded as JSON')
    expect(error.cause).to be_nil
  end

  describe 'connection' do
    let(:connections) { [] }

    before do
      allow(Net::HTTP).to receive(:new).and_wrap_original do |original, *args|
        original.call(*args).tap { |http| connections << http }
      end
      stub_request(:post, "#{base}/customers").to_return(body: '{"id":"CUST_1"}')
    end

    it 'disables retries, verifies TLS and applies the timeouts' do
      create_customer(build_client(read_timeout: 3))

      expect(connections.first).to have_attributes(
        max_retries: 0, use_ssl?: true, verify_mode: OpenSSL::SSL::VERIFY_PEER,
        open_timeout: 5, read_timeout: 3, write_timeout: 10
      )
    end

    it 'waits 30 s for an answer by default, so a slow write is not given up on' do
      create_customer(client)

      expect(connections.first).to have_attributes(read_timeout: 30)
    end

    it 'opens one connection per request' do
      2.times { create_customer(client) }

      expect(connections.size).to eq(2)
    end
  end

  it 'makes a single request after a timeout' do
    stub = stub_request(:put, "#{base}/subscriptions/SUBS_1/cancel").to_timeout

    expect do
      client.request(service: 'subscriptions.cancel', method: 'PUT',
        endpoint: '/subscriptions/{id}/cancel', params: { id: 'SUBS_1' }, expect: :any)
    end.to raise_error(PagBankSDK::NetworkError, &:timeout?)
    expect(stub).to have_been_requested.once
  end

  it 'does not follow redirects' do
    stub_request(:post, "#{base}/customers")
      .to_return(status: 302, headers: { 'Location' => 'https://elsewhere.test/' })

    expect { create_customer(client) }.to raise_error(PagBankSDK::Error) { |error|
      expect(error.class).to eq(PagBankSDK::Error)
      expect(error.status).to eq(302)
    }
    expect(a_request(:any, /elsewhere/)).not_to have_been_made
  end

  [Errno::ECONNREFUSED, SocketError, OpenSSL::SSL::SSLError, EOFError].each do |failure|
    it "turns #{failure} into NetworkError without the original cause" do
      stub_request(:post, "#{base}/customers").to_raise(failure.new('detail ?q=x'))

      error = capture_error { create_customer(client) }

      expect(error).to be_a(PagBankSDK::NetworkError)
      expect(error).to have_attributes(
        timeout?: false, status: nil, cause: nil,
        message: "network error (#{failure.name})"
      )
    end
  end

  describe 'success rules' do
    def answer(status, body, expect)
      stub_request(:post, "#{base}/customers").to_return(status:, body:)
      create_customer(client, expect:)
    end

    [200, 201, 202].each do |status|
      it "treats #{status} as success" do
        expect(answer(status, '{"id":"CUST_1"}', 'id')).to eq('id' => 'CUST_1')
      end
    end

    ['', '{}', '{"id":""}', '[]', '<html>', '"text"'].each do |body|
      it "raises InvalidResponse for a creation answered with #{body.inspect}" do
        expect { answer(200, body, 'id') }
          .to raise_error(PagBankSDK::InvalidResponse) { |e| expect(e.status).to eq(200) }
      end
    end

    ['', '<html>', "{\"a\":\"\xff\"}"].each do |body|
      it "raises InvalidResponse for a read answered with #{body.inspect}" do
        expect { answer(200, body, :json) }.to raise_error(PagBankSDK::InvalidResponse)
      end
    end

    ['', '{}', '<html>'].each do |body|
      it "accepts #{body.inspect} when any 2xx is a success" do
        expect { answer(200, body, :any) }.not_to raise_error
      end
    end

    it 'still raises on failure when any 2xx is a success' do
      expect { answer(500, '', :any) }.to raise_error(PagBankSDK::ServerError)
    end
  end
end
