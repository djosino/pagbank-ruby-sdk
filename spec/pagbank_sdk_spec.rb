# frozen_string_literal: true

require 'net/http'

RSpec.describe PagBankSDK do # rubocop:disable RSpec/SpecFilePathFormat
  it 'reads VERSION from REVISION' do
    expect(PagBankSDK::VERSION).to eq(File.read(RepoRoot.join('REVISION')).strip)
  end

  it 'blocks real network requests in specs' do
    expect { Net::HTTP.get(URI('https://sandbox.api.pagseguro.com/')) }
      .to raise_error(WebMock::NetConnectNotAllowedError)
  end
end
