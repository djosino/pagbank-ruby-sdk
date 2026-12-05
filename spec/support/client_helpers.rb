# frozen_string_literal: true

# A client against the sandbox that records every `on_request` entry.
module ClientHelpers
  BASE = 'https://sandbox.api.assinaturas.pagseguro.com'

  def entries
    @entries ||= []
  end

  def build_client(**)
    PagBankSDK::Client.new(
      token: 'fictitious-token', environment: :sandbox,
      on_request: ->(entry) { entries << entry }, **
    )
  end

  def create_customer(client = build_client, **)
    client.request(
      service: 'customers.create', method: 'POST', endpoint: '/customers',
      payload: { name: 'Fulano de Teste' }, expect: 'id', **
    )
  end

  def capture_error
    yield
    nil
  rescue PagBankSDK::Error => e
    e
  end
end

RSpec.configure { |config| config.include ClientHelpers }
