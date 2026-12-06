# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/criar-assinante
# https://developer.pagbank.com.br/reference/listar-assinantes
# https://developer.pagbank.com.br/reference/alterar-dados-de-pagamento-do-assinante
require 'json'
require 'uri'

RSpec.describe PagBankSDK::Resources::Customers do
  let(:id) { 'CUST_00000000-0000-0000-0000-000000000000' }
  let(:fixture) { File.read(RepoRoot.fixture('customer.json')) }
  let(:client) do
    build_client(idempotency_namespace: '00000000-1111-4222-8333-444444444444')
  end
  let(:cvv) { PagBankSDK::Card.security_code('47') }
  let(:items) do
    [{ type: 'CREDIT_CARD',
       card: { encrypted: 'blob-ficticio', security_code: cvv } }]
  end
  let(:items_json) do
    '[{"type":"CREDIT_CARD",' \
      '"card":{"encrypted":"blob-ficticio","security_code":"047"}}]'
  end

  # The documented 400 example.
  let(:refusal) do
    '{"error_messages":[{"error":"invalid_parameter",' \
      '"description":"blob-ficticio recusado",' \
      '"parameter_name":"address.postal_code"}]}'
  end

  def expect_no_card_data
    expect(entries).not_to be_empty
    expect(entries.inspect).not_to include('blob-ficticio')
    expect(entries.inspect).not_to include('047')
  end

  describe 'security_code' do
    invalid_codes = [47, 123, '47', '12345', '12a', ' 123', "123\n", '', nil]

    # Its fields only show once serialized.
    let(:wrapper) do
      Struct.new(:data) do
        def to_json(*args) = data.to_json(*args)
      end
    end

    def card_with(code)
      [{ type: 'CREDIT_CARD',
         card: { encrypted: 'blob-ficticio', security_code: code } }]
    end

    def writes(items)
      [
        -> { client.customers.create({ billing_info: items }, idempotency_key: 'a1') },
        -> { client.customers.update_billing_info(id, items, idempotency_key: 'a1') },
      ]
    end

    invalid_codes.each do |code|
      it "refuses #{code.inspect} before any request, without quoting it" do
        writes(card_with(code)).each do |write|
          expect(&write).to raise_error(PagBankSDK::InvalidInput) { |error|
            expect(error.message)
              .to eq('security_code must be a String of 3 or 4 digits')
          }
        end
        expect(a_request(:any, //)).not_to have_been_made
      end
    end

    it 'checks String keys too' do
      items = [{ 'card' => { 'security_code' => 123 } }]

      writes(items).each do |write|
        expect(&write).to raise_error(PagBankSDK::InvalidInput)
      end
      writes_with_string_root = lambda {
        client.customers.create({ 'billing_info' => items }, idempotency_key: 'a1')
      }
      expect(&writes_with_string_root).to raise_error(PagBankSDK::InvalidInput)
    end

    it 'checks what is sent, not only the Ruby objects given' do
      card = { security_code: 47 }

      [[wrapper.new({ card: })], [{ card: wrapper.new(card) }]].each do |items|
        writes(items).each do |write|
          expect(&write).to raise_error(PagBankSDK::InvalidInput)
        end
      end
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'checks a billing_info given as one Hash' do
      payload = { billing_info: { card: { security_code: 47 } } }

      expect { client.customers.create(payload, idempotency_key: 'a1') }
        .to raise_error(PagBankSDK::InvalidInput)
      expect(a_request(:any, //)).not_to have_been_made
    end

    ['007', '1234', :absent].each do |code|
      it "sends #{code.inspect} as given" do
        card = { encrypted: 'blob-ficticio' }
        card[:security_code] = code unless code == :absent
        stub_request(:any, /customers/).to_return(body: '{"id":"CUST_1"}')

        writes([{ card: }]).each(&:call)

        expect(a_request(:any, /customers/)
          .with { |request| request.body.include?(JSON.generate(card)) })
          .to have_been_made.twice
      end
    end
  end

  describe '#create' do
    let(:url) { "#{ClientHelpers::BASE}/customers" }
    let(:payload) { { name: 'Fulano de Teste', billing_info: items } }

    def create(**)
      client.customers.create(payload, idempotency_key: 'abc123', **)
    end

    it 'posts the payload, keeping security_code a String, and returns a Customer' do
      stub = stub_request(:post, url).with(
        body: "{\"name\":\"Fulano de Teste\",\"billing_info\":#{items_json}}",
        headers: { 'Authorization' => 'Bearer fictitious-token',
                   'Content-Type' => 'application/json', 'idempotency-key' => 'abc123' },
      ).to_return(status: 200, body: fixture)

      customer = create(context: { local_id: 7 })

      expect(customer).to be_a(PagBankSDK::Customer)
      expect(customer).to have_attributes(id:, tax_id: '12345678909')
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(
        service: 'customers.create', endpoint: '/customers',
        idempotency_key: 'abc123', context: { local_id: 7 }
      )
      expect_no_card_data
    end

    it 'derives the key from the parts' do
      vector = '11f6960c986d5787b08f01bc43e38b0d'
      stub = stub_request(:post, url).with(headers: { 'idempotency-key' => vector })
                                     .to_return(body: fixture)

      client.customers.create(payload, idempotency: [1, 'blob-ficticio'])

      expect(stub).to have_been_requested
    end

    it 'requires a key before any request' do
      expect { client.customers.create(payload) }.to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'refuses a payload that is not a Hash' do
      expect { client.customers.create(items, idempotency_key: 'abc') }
        .to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'raises InvalidResponse for a 2xx without id' do
      stub_request(:post, url).to_return(status: 200, body: '{}')

      expect { create }.to raise_error(PagBankSDK::InvalidResponse)
    end

    it 'exposes the refused fields without card data' do
      stub_request(:post, url).to_return(status: 400, body: refusal)

      error = capture_error { create }

      expect(error).to be_a(PagBankSDK::ValidationError)
      expect(error.fields).to eq(['address'])
      expect("#{error.message} #{error.body} #{error.errors}")
        .not_to include('blob-ficticio')
      expect_no_card_data
    end

    it 'keeps card data out of the hook after a timeout' do
      stub = stub_request(:post, url).to_timeout

      expect { create }.to raise_error(PagBankSDK::NetworkError)
      expect(stub).to have_been_requested.once
      expect_no_card_data
    end
  end

  describe '#update_billing_info' do
    let(:url) { "#{ClientHelpers::BASE}/customers/#{id}/billing_info" }

    def update(target = id, body = items, **)
      client.customers.update_billing_info(target, body, idempotency_key: 'abc123', **)
    end

    it 'puts the bare array and returns a Customer' do
      stub = stub_request(:put, url).with(
        body: items_json,
        headers: { 'Authorization' => 'Bearer fictitious-token',
                   'Content-Type' => 'application/json', 'idempotency-key' => 'abc123' },
      ).to_return(status: 200, body: fixture)

      customer = update(context: { local_id: 7 })

      expect(customer).to be_a(PagBankSDK::Customer)
      expect(customer.id).to eq(id)
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(
        service: 'customers.update_billing_info', method: 'PUT',
        endpoint: '/customers/{id}/billing_info',
        path: "/customers/#{id}/billing_info", context: { local_id: 7 }
      )
      expect_no_card_data
    end

    [[200, ''], [200, '{}'], [200, '<html>'], [201, '[]'], [204, '']]
      .each do |status, body|
        it "treats #{status} with #{body.inspect} as success" do
          stub_request(:put, url).to_return(status:, body:)

          expect(update).to be_a(PagBankSDK::Customer).and have_attributes(id: nil)
        end
      end

    it 'requires a key before any request' do
      expect { client.customers.update_billing_info(id, items) }
        .to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    ['', nil, '.', '..'].each do |invalid|
      it "refuses the id #{invalid.inspect} before any request" do
        expect { update(invalid) }.to raise_error(ArgumentError)
        expect(a_request(:any, //)).not_to have_been_made
      end
    end

    it 'encodes the id' do
      stub = stub_request(:put, "#{ClientHelpers::BASE}/customers/a%2Fb/billing_info")
             .to_return(body: '{}')

      update('a/b')

      expect(stub).to have_been_requested
    end

    it 'refuses items that are not an Array' do
      expect { update(id, { billing_info: items }) }.to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'raises the typed error of a refusal' do
      stub_request(:put, url).to_return(status: 400, body: refusal)

      expect { update }.to raise_error(PagBankSDK::ValidationError) { |error|
        expect(error.fields).to eq(['address'])
      }
      expect_no_card_data
    end
  end

  describe 'listing' do
    let(:url) { "#{ClientHelpers::BASE}/customers?limit=100&offset=0" }
    let(:body) { "{\"result_set\":{\"total\":1},\"customers\":[#{fixture}]}" }

    it 'returns Customer objects and keeps personal data out of the hook' do
      stub_request(:get, url).to_return(body:)

      customers = client.customers.all(context: { local_id: 7 })

      expect(customers).to all(be_a(PagBankSDK::Customer))
      expect(customers.map(&:tax_id)).to eq(['12345678909'])
      expect(entries.last).to include(
        service: 'customers.all', method: 'GET', endpoint: '/customers',
        path: '/customers', context: { local_id: 7 }
      )
      expect(entries.inspect).not_to include('12345678909', 'assinante@example.com')
    end

    it 'names the service each' do
      stub_request(:get, url).to_return(body:)

      client.customers.each { |customer| expect(customer.id).to eq(id) }

      expect(entries.last).to include(service: 'customers.each')
    end
  end

  describe '#search' do
    let(:url) { "#{ClientHelpers::BASE}/customers" }
    let(:found) { "{\"result_set\":{\"total\":9},\"customers\":[#{fixture}]}" }

    it 'sends q as a header and returns one page with the total' do
      stub = stub_request(:get, url).with(headers: { 'q' => '12345678909' })
                                    .to_return(body: found)

      result = client.customers.search('12345678909')

      expect(result).to be_a(PagBankSDK::SearchResult)
      expect(result.items.map(&:id)).to eq([id])
      expect(result.total).to eq(9)
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(
        service: 'customers.search', endpoint: '/customers', path: '/customers',
      )
      expect(entries.inspect).not_to include('12345678909')
    end

    # The sandbox finds "José" only when the term is sent as "Jose" (D-10).
    {
      'José' => 'Jose', 'João Teste' => 'Joao Teste', 'Ação' => 'Acao',
      "Jose\u0301" => 'Jose', 'Ça va' => 'Ca va', '12345678909' => '12345678909',
      'a+b@example.com' => 'a+b@example.com', 'Łódź' => 'Łodz'
    }.each do |term, sent|
      it "sends #{term.inspect} as #{sent.inspect}" do
        stub = stub_request(:get, url).with(headers: { 'q' => sent })
                                      .to_return(body: found)

        client.customers.search(term)

        expect(stub).to have_been_requested.once
      end
    end

    it 'keeps the marks of other scripts' do
      term = "\u0915\u093F"
      stub = stub_request(:get, url).with(headers: { 'q' => term })
                                    .to_return(body: found)

      client.customers.search(term)

      expect(stub).to have_been_requested.once
    end

    it 'refuses a term that is only accent marks, before any request' do
      expect { client.customers.search("\u0301") }.to raise_error(
        ArgumentError, 'term must be a non-blank, single-line UTF-8 String'
      )
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'erases the form that was sent, as the API echoes it' do
      stub_request(:get, url).to_return(status: 400, body: echo('Jose'))

      error = capture_error { client.customers.search('José') }

      expect(error.message).to include("busca '[FILTERED]' recusada")
      expect(entries.last[:response_body].values_at('searched', 'upper'))
        .to eq(['[FILTERED]', '[FILTERED]'])
    end

    it 'erases the form that was typed, if the API echoes that one' do
      stub_request(:get, url).to_return(status: 400, body: echo('José'))

      capture_error { client.customers.search('José') }

      expect(entries.last[:response_body].values_at('searched', 'upper'))
        .to eq(['[FILTERED]', '[FILTERED]'])
    end

    it 'offers no way to send q in the query string, which is not documented' do
      expect { client.customers.search('Fulano', via: :query) }
        .to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end

    it 'sends offset as the page number, and limit, only when given' do
      stub = stub_request(:get, "#{url}?offset=1&limit=2").to_return(body: found)

      client.customers.search('Fulano', offset: 1, limit: 2)

      expect(stub).to have_been_requested
    end

    it 'returns an empty result without a total' do
      stub_request(:get, url).to_return(body: '{"customers":[]}')

      expect(client.customers.search('Fulano'))
        .to have_attributes(items: [], total: nil)
    end

    ['{}', '[]', '{"customers":null}', '{"customers":["x"]}', '<html>',
     '{"customers":[{}]}', '{"customers":[{"id":""}]}', '{"customers":[{"id":7}]}']
      .each do |body|
        it "raises instead of reading #{body} as no results" do
          stub_request(:get, url).to_return(body:)

          expect { client.customers.search('Fulano') }
            .to raise_error(PagBankSDK::InvalidResponse)
        end
      end

    it 'raises the typed error of a failure' do
      stub_request(:get, url).to_return(status: 500, body: '')

      expect { client.customers.search('Fulano') }
        .to raise_error(PagBankSDK::ServerError)
    end

    [nil, '', '  ', 123, "a\nb", "Ana\r", "\xFF", 'Ana'.b].each do |term|
      it "refuses the term #{term.inspect} before any request" do
        expect { client.customers.search(term) }.to raise_error(
          ArgumentError, 'term must be a non-blank, single-line UTF-8 String'
        )
        expect(a_request(:any, //)).not_to have_been_made
      end
    end

    [{ offset: -1 }, { offset: '1' }, { limit: 0 }, { limit: 1.5 }].each do |options|
      it "refuses #{options} before any request" do
        expect { client.customers.search('Fulano', **options) }
          .to raise_error(ArgumentError)
        expect(a_request(:any, //)).not_to have_been_made
      end
    end

    # The API repeats the term in free text, under another key, as a number and in a
    # link.
    def echo(term, number: nil)
      JSON.generate(
        error_messages: [{ code: '400', description: "busca '#{term}' recusada" }],
        searched: term, upper: term.upcase, number:,
        link: "/customers?q=#{URI.encode_www_form_component(term)}&x=1",
        other: 'Anatomia 4700'
      )
    end

    terms = ['Zé', 'Ana', 'W', '047', 'João Teste', 'a+b@example.com']

    terms.each do |term|
      it "erases #{term.inspect} from the hook and the error" do
        number = Integer(term, 10, exception: false)
        stub_request(:get, url).to_return(status: 400, body: echo(term, number:))

        error = capture_error { client.customers.search(term) }

        entry = entries.last
        body = entry[:response_body]
        expect(error.message).to include("busca '[FILTERED]' recusada")
        expect(error.body).to eq(body)
        expect(body.values_at('searched', 'upper'))
          .to eq(['[FILTERED]', '[FILTERED]'])
        expect(body['link']).to eq('/customers?q=[FILTERED]&x=1')
        expect(body['number']).to eq(number && '[FILTERED]')
        expect(entry).to include(path: '/customers', endpoint: '/customers')
      end
    end

    # RFC 9110 5.5: a recipient trims the whitespace around a header value.
    [' Zé ', 'Ana ', ' Maria Teste', '047 ', ' W '].each do |term|
      it "erases #{term.inspect} echoed without the surrounding spaces" do
        stub_request(:get, url).to_return(status: 400, body: echo(term.strip))

        error = capture_error { client.customers.search(term) }

        body = entries.last[:response_body]
        expect(error.message).to include('[FILTERED]')
        expect(body.values_at('searched', 'upper'))
          .to eq(['[FILTERED]', '[FILTERED]'])
        expect(body['link']).to eq('/customers?q=[FILTERED]&x=1')
      end
    end

    {
      '123.456.789-09' => ['12345678909', 12_345_678_909],
      '12345678909' => ['123.456.789-09', nil],
      '11.222.333/0001-81' => ['11222333000181', 11_222_333_000_181],
      '11222333000181' => ['11.222.333/0001-81', nil],
    }.each do |term, (echoed, number)|
      it "erases the document #{term} echoed as #{echoed}" do
        stub_request(:get, url).to_return(
          status: 400, body: JSON.generate(searched: echoed, number:),
        )

        capture_error { client.customers.search(term) }

        expect(entries.last[:response_body]).to eq(
          'searched' => '[FILTERED]', 'number' => number && '[FILTERED]',
        )
      end
    end

    it 'erases a short term only as a whole word' do
      stub_request(:get, url).to_return(status: 400, body: echo('Ana'))

      capture_error { client.customers.search('Ana') }

      expect(entries.last[:response_body]['other']).to eq('Anatomia 4700')
    end

    it 'keeps the term out of a network error' do
      stub_request(:get, /customers/).to_timeout

      error = capture_error { client.customers.search('Ana') }

      expect([error.message, error.cause, entries.inspect].inspect)
        .not_to include('Ana')
    end
  end

  describe '#search_by_reference_id' do
    let(:url) { "#{ClientHelpers::BASE}/customers" }

    it 'sends reference_id in the query string and returns one page' do
      stub = stub_request(:get, "#{url}?reference_id=ref-1&offset=1&limit=2")
             .to_return(body: "{\"customers\":[#{fixture}]}")

      result = client.customers.search_by_reference_id('ref-1', offset: 1, limit: 2)

      expect(result.items.map(&:id)).to eq([id])
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(
        service: 'customers.search_by_reference_id', path: '/customers',
      )
    end

    # D-8: with reference_id the sandbox sent total 10 with 1 item, the unfiltered
    # count of every subscriber.
    it 'returns no total, as result_set.total ignores the filter' do
      stub_request(:get, "#{url}?reference_id=ref-1")
        .to_return(body: "{\"result_set\":{\"total\":10},\"customers\":[#{fixture}]}")

      result = client.customers.search_by_reference_id('ref-1')

      expect(result).to have_attributes(total: nil)
      expect(result.items.map(&:id)).to eq([id])
    end

    it 'still raises instead of reading an unexpected body as no results' do
      stub_request(:get, "#{url}?reference_id=ref-1")
        .to_return(body: '{"result_set":{"total":10}}')

      expect { client.customers.search_by_reference_id('ref-1') }
        .to raise_error(PagBankSDK::InvalidResponse)
    end

    it 'accepts 65 characters' do
      stub = stub_request(:get, url).with(query: { 'reference_id' => 'a' * 65 })
                                    .to_return(body: '{"customers":[]}')

      client.customers.search_by_reference_id('a' * 65)

      expect(stub).to have_been_requested
    end

    [nil, '', '  ', 7, "a\nb", 'a' * 66].each do |value|
      it "refuses #{value.inspect} before any request" do
        expect { client.customers.search_by_reference_id(value) }
          .to raise_error(ArgumentError)
        expect(a_request(:any, //)).not_to have_been_made
      end
    end
  end
end
