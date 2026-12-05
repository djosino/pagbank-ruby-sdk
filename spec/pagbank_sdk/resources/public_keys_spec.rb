# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/consultar-chave-publica-pagamento-recorrente
# https://developer.pagbank.com.br/reference/criar-chave-publica-pagamento-recorrente
RSpec.describe PagBankSDK::Resources::PublicKeys do
  let(:url) { "#{ClientHelpers::BASE}/public-keys" }
  let(:answer) { '{"public_key":"RklDVElDSU8=","created_at":1580237849044}' }
  let(:public_keys) { build_client.public_keys }

  invalid_bodies = [
    '', '{}', '[]', '{"public_key":""}', '{"public_key":123}', '{"public_key":{}}'
  ]

  { fetch: :get, create: :put }.each do |operation, verb|
    describe "##{operation}" do
      it 'sends no body and no idempotency key, and returns the String' do
        stub = stub_request(verb, url)
               .with(headers: { 'Authorization' => 'Bearer fictitious-token' })
               .to_return(status: 200, body: answer)

        expect(public_keys.public_send(operation, context: { local_id: 7 }))
          .to eq('RklDVElDSU8=')
        expect(stub).to have_been_requested.once
        expect(WebMock).to(have_requested(verb, url).with do |request|
          request.body.to_s.empty? && !request.headers.key?('Idempotency-Key')
        end)
        expect(entries.last).to include(
          service: "public_keys.#{operation}", endpoint: '/public-keys',
          context: { local_id: 7 }
        )
      end

      invalid_bodies.each do |body|
        it "raises InvalidResponse for #{body.inspect}" do
          stub_request(verb, url).to_return(status: 200, body:)

          expect { public_keys.public_send(operation) }
            .to raise_error(PagBankSDK::InvalidResponse)
        end
      end

      it 'raises the typed error of a failure' do
        stub_request(verb, url).to_return(status: 401)

        expect { public_keys.public_send(operation) }
          .to raise_error(PagBankSDK::Unauthorized)
      end
    end
  end

  it 'never creates a key while fetching' do
    stub_request(:get, url).to_return(status: 404)

    expect { public_keys.fetch }.to raise_error(PagBankSDK::NotFound)
    expect(a_request(:put, url)).not_to have_been_made
  end
end
