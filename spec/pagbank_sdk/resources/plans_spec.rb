# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/criar-plano
# https://developer.pagbank.com.br/reference/objeto-plano
RSpec.describe PagBankSDK::Resources::Plans do
  let(:url) { "#{ClientHelpers::BASE}/plans" }
  let(:fixture) { File.read(RepoRoot.fixture('plan.json')) }
  let(:payload) do
    { name: 'Plano Ficticio', amount: { value: 150_099, currency: 'BRL' } }
  end
  let(:namespace) { '00000000-1111-4222-8333-444444444444' }

  def create(**)
    build_client.plans.create(payload, **)
  end

  it 'posts the payload with the API names and returns a Plan' do
    stub = stub_request(:post, url).with(
      body: '{"name":"Plano Ficticio","amount":{"value":150099,"currency":"BRL"}}',
      headers: { 'Authorization' => 'Bearer fictitious-token',
                 'Content-Type' => 'application/json' },
    ).to_return(status: 200, body: fixture)

    plan = create(context: { local_id: 7 })

    expect(plan).to be_a(PagBankSDK::Plan)
    expect(plan.id).to eq('PLAN_00000000-0000-0000-0000-000000000000')
    expect(stub).to have_been_requested.once
    expect(entries.last).to include(
      service: 'plans.create', method: 'POST', endpoint: '/plans', path: '/plans',
      idempotency_key: nil, context: { local_id: 7 }
    )
  end

  it 'sends no idempotency key unless asked' do
    stub_request(:post, url).to_return(body: fixture)

    create

    expect(WebMock).to(have_requested(:post, url).with do |request|
      !request.headers.key?('Idempotency-Key')
    end)
  end

  it 'sends a ready key' do
    stub = stub_request(:post, url).with(headers: { 'idempotency-key' => 'abc123' })
                                   .to_return(body: fixture)

    create(idempotency_key: 'abc123')

    expect(stub).to have_been_requested
  end

  it 'derives the key from the parts' do
    vector = '11f6960c986d5787b08f01bc43e38b0d'
    stub = stub_request(:post, url).with(headers: { 'idempotency-key' => vector })
                                   .to_return(body: fixture)

    build_client(idempotency_namespace: namespace)
      .plans.create(payload, idempotency: [1, 'blob-ficticio'])

    expect(stub).to have_been_requested
  end

  it 'refuses both kinds of key before any request' do
    expect { create(idempotency: ['a'], idempotency_key: 'abc') }
      .to raise_error(ArgumentError)
    expect(a_request(:any, //)).not_to have_been_made
  end

  [nil, [], 'name=x'].each do |invalid|
    it "refuses the payload #{invalid.inspect} before any request" do
      expect { build_client.plans.create(invalid) }.to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end
  end

  ['{}', '', '{"id":""}'].each do |body|
    it "raises InvalidResponse for a 2xx without id: #{body.inspect}" do
      stub_request(:post, url).to_return(status: 200, body:)

      expect { create }.to raise_error(PagBankSDK::InvalidResponse)
    end
  end

  it 'raises the typed error of a refusal' do
    stub_request(:post, url).to_return(
      status: 400,
      body: '{"error_messages":[{"error":"invalid_parameter",' \
            '"parameter_name":"amount.value"}]}',
    )

    expect { create }.to raise_error(PagBankSDK::ValidationError) { |error|
      expect(error.fields).to eq(['amount'])
    }
  end
end
