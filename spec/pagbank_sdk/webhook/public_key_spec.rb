# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/validacao-de-autenticidade
RSpec.describe PagBankSDK::Webhook::PublicKey do
  let(:url) { 'https://sandbox.api.pagseguro.com/public-keys?type=webhook' }

  def fetch(**options)
    PagBankSDK::Webhook.fetch_public_key(token: 'fictitious-token', **options)
  end

  it 'reads the key from the sandbox host' do
    stub = stub_request(:get, url)
           .with(headers: { 'Authorization' => 'Bearer fictitious-token' })
           .to_return(body: '{"public_key":"RklDVElDSU8=","links":[]}')

    expect(fetch(environment: :sandbox)).to eq('RklDVElDSU8=')
    expect(stub).to have_been_requested.once
  end

  it 'uses base_url over the environment' do
    stub_request(:get, 'https://keys.test/public-keys?type=webhook')
      .to_return(body: '{"public_key":"RklDVElDSU8="}')

    expect(fetch(environment: :sandbox, base_url: 'https://keys.test'))
      .to eq('RklDVElDSU8=')
  end

  [{}, { environment: :production }, { base_url: 'http://keys.test' }].each do |options|
    it "raises ArgumentError without any request for #{options}" do
      expect { fetch(**options) }.to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end
  end

  { 'missing' => '{"links":["leak"]}',
    'empty' => '{"public_key":"","links":["leak"]}',
    'a number' => '{"public_key":987654}',
    'an object' => '{"public_key":{"leak":1}}',
    'an empty object' => '{"public_key":{}}',
    'a list' => '{"public_key":["leak"]}',
    'a boolean' => '{"public_key":false}' }.each do |label, body|
    it "raises InvalidResponse with the status when public_key is #{label}" do
      stub_request(:get, url).to_return(body:)

      expect { fetch(environment: :sandbox) }
        .to raise_error(PagBankSDK::InvalidResponse) do |error|
          expect(error).to have_attributes(status: 200, cause: nil)
          expect(error.message).not_to match(/leak|987654/)
        end
    end
  end

  it 'raises the typed error of a failure' do
    stub_request(:get, url).to_return(status: 401)

    expect { fetch(environment: :sandbox) }.to raise_error(PagBankSDK::Unauthorized)
  end
end
