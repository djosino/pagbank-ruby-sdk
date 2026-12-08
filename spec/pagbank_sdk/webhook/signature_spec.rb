# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/validacao-de-autenticidade
RSpec.describe PagBankSDK::Webhook::Signature do
  let(:pair) { OpenSSL::PKey::EC.generate('prime256v1') }
  let(:public_key) { base64(pair.public_to_der) }
  let(:body) { '{"event":"subscription.initial", "name":"João de Teste"}' }
  let(:signature) { sign(pair, body) }

  def base64(bytes)
    [bytes].pack('m0')
  end

  def sign(key, content)
    base64(key.sign('SHA256', content))
  end

  def valid?(raw = body, header = signature, key = public_key)
    PagBankSDK::Webhook.valid_signature?(raw, header, key)
  end

  it 'accepts a signature of the raw body, whatever its encoding label' do
    expect(valid?).to be(true)
    expect(valid?(body.b)).to be(true)
  end

  # Observed in the sandbox on 2026-12-08 (issue #58): one Base64 signature, no comma,
  # over the compact body as delivered, with the key of GET /public-keys/webhook.
  it 'accepts the observed form: a single signature over a delivered body' do
    path = RepoRoot.fixture('webhook', 'subscription_initial_approved.json')
    delivered = JSON.generate(JSON.parse(File.read(path))).b

    expect(valid?(delivered, sign(pair, delivered))).to be(true)
  end

  it 'rejects a body changed by a re-serialization' do
    expect(valid?(JSON.generate(JSON.parse(body)))).to be(false)
  end

  it 'rejects a signature from another key' do
    other = OpenSSL::PKey::EC.generate('prime256v1')

    expect(valid?(body, sign(other, body))).to be(false)
  end

  it 'accepts one valid signature among several, with spaces' do
    other = sign(OpenSSL::PKey::EC.generate('prime256v1'), body)
    header = " #{other} , not-base64!, #{base64('not DER')} , #{signature} "

    expect(valid?(body, header)).to be(true)
  end

  [nil, '', ' , ', 'not-base64!', 'AAAA', "\xff\xfe", 1].each do |header|
    it "returns false for the header #{header.inspect}" do
      expect(valid?(body, header)).to be(false)
    end
  end

  [nil, '', 'not-base64!', 'AAAA', "\xff", 1].each do |key|
    it "returns false for the public key #{key.inspect}" do
      expect(valid?(body, signature, key)).to be(false)
    end
  end

  it 'returns false for a body that is not a String' do
    expect(valid?(nil)).to be(false)
    expect(valid?({})).to be(false)
  end

  it 'rejects a key that is not EC, even with a matching signature' do
    rsa = OpenSSL::PKey::RSA.generate(2048)

    expect(valid?(body, sign(rsa, body), base64(rsa.public_to_der))).to be(false)
  end

  it 'returns false for a private key, even with a matching signature' do
    expect(valid?(body, signature, base64(pair.private_to_der))).to be(false)
    expect(valid?(body, signature, base64(pair.to_der))).to be(false)
  end

  it 'returns false for an encrypted key without prompting for a password' do
    encrypted = pair.private_to_der(OpenSSL::Cipher.new('aes-256-cbc'), 'fictitious')

    expect(valid?(body, signature, base64(encrypted))).to be(false)
  end
end
