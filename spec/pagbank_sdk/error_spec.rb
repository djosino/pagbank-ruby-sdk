# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/codigos-de-erros-assinaturas
RSpec.describe PagBankSDK::Error do
  let(:base) { ClientHelpers::BASE }

  def failure(status, body)
    stub_request(:post, "#{base}/customers").to_return(status:, body:)
    capture_error { create_customer }
  end

  {
    400 => PagBankSDK::ValidationError, 406 => PagBankSDK::ValidationError,
    415 => PagBankSDK::ValidationError, 401 => PagBankSDK::Unauthorized,
    403 => PagBankSDK::Unauthorized, 404 => PagBankSDK::NotFound,
    409 => PagBankSDK::Conflict, 422 => PagBankSDK::Unprocessable,
    500 => PagBankSDK::ServerError, 503 => PagBankSDK::ServerError,
    302 => described_class, 418 => described_class
  }.each do |status, klass|
    it "raises #{klass} for #{status}" do
      expect(failure(status, '{}')).to have_attributes(class: klass, status:)
    end
  end

  [
    PagBankSDK::NetworkError, PagBankSDK::InvalidResponse, PagBankSDK::InvalidInput,
    PagBankSDK::IncompleteListing, PagBankSDK::Unprocessable
  ].each do |klass|
    it "makes #{klass} a PagBankSDK::Error" do
      expect(klass.new('x')).to be_a(described_class)
    end
  end

  # A rescue of AmbiguousSubscription written before AmbiguousMatch keeps working.
  [PagBankSDK::AmbiguousSubscription, PagBankSDK::AmbiguousPlan].each do |klass|
    it "makes #{klass} an AmbiguousMatch with frozen ids" do
      error = klass.new('x', ids: ['PLAN_1'])

      expect(error).to be_a(PagBankSDK::AmbiguousMatch).and be_a(described_class)
      expect(error.ids).to eq(['PLAN_1']).and be_frozen
    end
  end

  it 'exposes error_messages and the fields they point at' do
    messages = [
      { code: '40002', error: 'invalid_parameter', description: 'must not be blank',
        parameter_name: 'phones[0].number' },
      { code: '40002', parameter_name: 'phones.area' },
      { code: '40002', parameter_name: 'tax_id' },
      { code: '40002' },
    ]

    error = failure(400, { error_messages: messages }.to_json)

    expect(error.errors.first).to eq(
      'code' => '40002', 'error' => 'invalid_parameter',
      'description' => 'must not be blank', 'parameter_name' => 'phones[0].number'
    )
    expect(error.fields).to eq(%w[phones tax_id])
    expect(error.message).to start_with(
      'PagBank request failed (HTTP 400); 40002 phones[0].number must not be blank',
    )
  end

  it 'replaces a non JSON body with its size' do
    error = failure(502, '<html>ç</html>')

    expect(error.body).to eq('[não JSON: 15 bytes]')
    expect(error.errors).to eq([])
    expect(error.fields).to eq([])
  end

  it 'ignores error_messages in an unexpected shape' do
    expect(failure(400, '{"error_messages":"x"}').errors).to eq([])
  end

  it 'masks email and long numbers in descriptions and in the message' do
    description = 'a@example.test cpf 123.456.789-09 card 4111 1111 1111 1111 code 40002'

    error = failure(400, { error_messages: [{ description: }] }.to_json)

    masked = '[FILTERED] cpf [FILTERED] card [FILTERED] code 40002'
    expect(error.errors.first['description']).to eq(masked)
    expect(error.body['error_messages'].first['description']).to eq(masked)
    expect(error.message).to end_with(masked)
  end

  it 'never carries the token or an echoed personal value' do
    description = 'Fulano de Teste is invalid, token fictitious-token'
    body = { error_messages: [{ description: }], detail: description }.to_json

    error = failure(400, body)

    expect([error.message, error.body, error.errors].to_s)
      .not_to match(/Fulano|fictitious-token/)
  end
end
