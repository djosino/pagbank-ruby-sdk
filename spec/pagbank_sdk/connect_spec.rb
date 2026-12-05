# frozen_string_literal: true

require 'pp'

# A pair generated for this run: no key is versioned. Generated once, RSA is slow.
module ConnectKeys
  PAIR = OpenSSL::PKey::RSA.new(2048)
end

# https://developer.pagbank.com.br/docs/connect-challenge
# https://developer.pagbank.com.br/reference/obter-access-token
RSpec.describe PagBankSDK::Connect do
  let(:key) { ConnectKeys::PAIR }
  let(:private_pem) { key.private_to_pem }
  let(:url) { 'https://sandbox.api.pagseguro.com/oauth2/token' }
  let(:token) { '898a9c83-4b41-4363-9e10-6177053ba648' }
  let(:secret) { 'fictitious-challenge' }
  let(:response) { { access_token: token, challenge: encrypt(secret) } }

  def encrypt(text, mgf1: 'sha256')
    options = { 'rsa_padding_mode' => 'oaep', 'rsa_oaep_md' => 'sha256',
                'rsa_mgf1_md' => mgf1 }
    [key.public_key.encrypt(text, options)].pack('m0')
  end

  def connect(**)
    described_class.new(
      token: 'fictitious-token', private_key: private_pem, environment: :sandbox,
      on_request: ->(entry) { entries << entry }, **
    )
  end

  def stub_token(status: 200, body: response.to_json)
    stub_request(:post, url).to_return(status:, body:)
  end

  describe '.public_key_for' do
    it 'derives the X.509 public key' do
      expect(described_class.public_key_for(private_pem)).to eq(key.public_to_pem)
      expect(described_class.public_key_for(private_pem))
        .to start_with('-----BEGIN PUBLIC KEY-----')
    end

    it 'accepts a PKCS#1 PEM' do
      expect(described_class.public_key_for(key.to_pem)).to eq(key.public_to_pem)
    end

    {
      'garbage' => 'not-a-key',
      'a public key' => ConnectKeys::PAIR.public_to_pem,
      'an encrypted key' => ConnectKeys::PAIR.private_to_pem(
        OpenSSL::Cipher.new('aes-256-cbc'), 'passphrase'
      ),
      'nil' => nil,
    }.each do |label, source|
      it "rejects #{label}" do
        expect { described_class.public_key_for(source) }.to raise_error(
          ArgumentError, 'private_key must be an unencrypted RSA private key'
        ) { |error| expect(error.cause).to be_nil }
      end
    end
  end

  describe '.decrypt' do
    it 'decrypts with a PEM or a key object' do
      expect(described_class.decrypt(encrypt(secret), private_pem)).to eq(secret)
      expect(described_class.decrypt(encrypt(secret), key)).to eq(secret)
    end

    it 'accepts line breaks in the base64' do
      wrapped = encrypt(secret).scan(/.{1,60}/).join("\n")

      expect(described_class.decrypt(wrapped, key)).to eq(secret)
    end

    it 'keeps binary content as bytes' do
      expect(described_class.decrypt(encrypt("\xFF\x00".b), key)).to eq("\xFF\x00".b)
    end

    it 'requires SHA-256 in MGF1' do
      expect { described_class.decrypt(encrypt(secret, mgf1: 'sha1'), key) }
        .to raise_error(PagBankSDK::Error, 'could not decrypt the challenge')
    end

    ['%%leak%%', '', 'bGVhaw==', nil, 123].each do |input|
      it "raises without content or cause for #{input.inspect}" do
        expect { described_class.decrypt(input, key) }.to raise_error(
          PagBankSDK::Error, 'could not decrypt the challenge'
        ) { |error| expect(error.cause).to be_nil }
      end
    end

    it 'reports a bad key as an argument mistake' do
      expect { described_class.decrypt(encrypt(secret), 'not-a-key') }
        .to raise_error(ArgumentError, /private_key/)
    end
  end

  describe 'configuration' do
    { sandbox: 'https://sandbox.api.pagseguro.com',
      production: 'https://api.pagseguro.com' }.each do |environment, host|
      it "uses the documented #{environment} host" do
        expect(connect(environment:).base_url).to eq(host)
      end
    end

    it 'lets base_url override the environment' do
      expect(connect(base_url: 'https://example.test/').base_url)
        .to eq('https://example.test')
    end

    it 'requires an environment or base_url' do
      expect { connect(environment: nil) }.to raise_error(ArgumentError, /base_url/)
    end

    it 'validates the private key at once' do
      expect { connect(private_key: 'not-a-key') }
        .to raise_error(ArgumentError, /private_key/)
    end

    it 'never shows the token, the key or the client secret' do
      client = connect(client_secret: 'fictitious-secret')
      shown = [client.inspect, client.pretty_inspect, client.to_s]

      expect(shown.join).not_to match(/fictitious|PRIVATE|RSA/)
    end
  end

  describe '#challenge' do
    it 'posts the documented request and returns the decrypted challenge' do
      stub = stub_token.with(
        body: '{"grant_type":"challenge","scope":"certificate.create"}',
        headers: { 'Authorization' => 'Bearer fictitious-token',
                   'Content-Type' => 'application/json' },
      )

      result = connect.challenge

      expect(stub).to have_been_requested.once
      expect(result.to_h).to eq(access_token: token, challenge: secret)
    end

    it 'sends no client headers unless informed' do
      stub_token

      connect.challenge

      expect(a_request(:post, url).with do |request|
        request.headers.keys.none? { |name| name.downcase.start_with?('x_client') }
      end).to have_been_made
    end

    it 'sends the client headers when informed' do
      stub = stub_token.with(
        headers: { 'X_CLIENT_ID' => 'fictitious-id',
                   'X_CLIENT_SECRET' => 'fictitious-secret' },
      )

      connect(client_id: 'fictitious-id', client_secret: 'fictitious-secret').challenge

      expect(stub).to have_been_requested
    end

    it 'never caches the token' do
      stub = stub_token
      client = connect

      2.times { client.challenge }

      expect(stub).to have_been_requested.twice
    end

    it 'never shows the result values' do
      stub_token

      result = connect.challenge
      shown = [result.inspect, result.to_s, result.pretty_inspect, [result].inspect,
               { result: }.pretty_inspect]

      expect(shown.join).not_to include(token, secret)
    end

    it 'keeps the body away from the hook' do
      stub_token

      connect.challenge(context: { account: 1 })

      expect(entries.first).to include(
        service: 'connect.challenge', endpoint: '/oauth2/token',
        response_status: 200, response_body: nil, context: { account: 1 }
      )
      expect(entries.to_s).not_to include(token, secret, response[:challenge])
    end

    {
      'no challenge' => { access_token: 'leak-token' },
      'no access_token' => { challenge: 'leak-challenge' },
      'a numeric access_token' => { access_token: 123_456, challenge: 'leak-challenge' },
    }.each do |label, body|
      it "raises InvalidResponse without the body for #{label}" do
        stub_token(body: body.to_json)

        error = capture_error { connect.challenge }

        expect(error).to be_a(PagBankSDK::InvalidResponse)
        expect(error.body).to be_nil
        expect([error.message, error.inspect, entries].join).not_to include('leak')
      end
    end

    it 'raises without content when the challenge cannot be decrypted' do
      stub_token(body: { access_token: token, challenge: 'bGVhaw==' }.to_json)

      error = capture_error { connect.challenge }

      expect(error.message).to eq('could not decrypt the challenge')
      expect(error.body).to be_nil
    end

    it 'masks a client secret echoed by the API' do
      description = 'bad fictitious-secret'
      stub_token(status: 401,
        body: { error_messages: [{ description: }] }.to_json)

      error = capture_error do
        connect(client_secret: 'fictitious-secret').challenge
      end

      expect(error).to be_a(PagBankSDK::Unauthorized)
      expect([error.message, error.errors, entries].to_s)
        .not_to include('fictitious-secret')
    end
  end
end
