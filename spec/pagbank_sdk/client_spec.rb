# frozen_string_literal: true

require 'pp'

RSpec.describe PagBankSDK::Client do
  let(:base) { ClientHelpers::BASE }

  def new_client(**)
    described_class.new(token: 'fictitious-token', **)
  end

  describe 'configuration' do
    it 'uses the documented sandbox host' do
      expect(new_client(environment: :sandbox).base_url)
        .to eq('https://sandbox.api.assinaturas.pagseguro.com')
    end

    # https://developer.pagbank.com.br/docs/criptografia-e-chave-publica (P-1)
    it 'uses the documented production host' do
      expect(new_client(environment: :production).base_url)
        .to eq('https://api.assinaturas.pagseguro.com')
    end

    it 'lets base_url override the environment' do
      client = new_client(environment: :production, base_url: 'https://example.test/api/')

      expect(client.base_url).to eq('https://example.test/api')
    end

    ['', '  ', "abc\n", nil, :token].each do |token|
      it "rejects the token #{token.inspect}" do
        expect { described_class.new(token:, environment: :sandbox) }
          .to raise_error(ArgumentError, /token/)
      end
    end

    [nil, :staging, 'sandbox', 'production'].each do |environment|
      it "rejects environment #{environment.inspect} without base_url" do
        expect { new_client(environment:) }.to raise_error(ArgumentError, /base_url/)
      end
    end

    ['http://example.test', 'example.test', 'https://', '', 'https://a b',
     'https://user:pass@example.test', 'https://example.test?q=1'].each do |url|
      it "rejects base_url #{url.inspect}" do
        expect { new_client(base_url: url) }
          .to raise_error(ArgumentError, 'base_url must be a plain https URL')
      end
    end

    it 'keeps the idempotency namespace' do
      namespace = '00000000-1111-4222-8333-444444444444'
      client = new_client(environment: :sandbox, idempotency_namespace: namespace)

      expect(client.idempotency_namespace).to eq(namespace)
    end

    it 'never shows the token' do
      client = new_client(environment: :sandbox)
      shown = [client.inspect, client.pretty_inspect, client.to_s,
               client.instance_variable_get(:@transport).inspect]

      expect(shown.join).not_to include('fictitious-token')
    end
  end

  it 'keeps clients apart, including across threads' do
    stub_request(:get, "#{base}/plans")
      .to_return do |request|
        { body: { 'seen' => request.headers['Authorization'] }.to_json }
      end
    clients = %w[token-one token-two].map do |token|
      described_class.new(token:, environment: :sandbox)
    end

    results = Array.new(20) do |index|
      Thread.new do
        response = clients[index % 2].request(
          service: 'plans.each', method: 'GET', endpoint: '/plans',
        )
        [index % 2, response['seen']]
      end
    end.map(&:value)

    expect(results.uniq).to contain_exactly(
      [0, 'Bearer token-one'], [1, 'Bearer token-two']
    )
  end
end
