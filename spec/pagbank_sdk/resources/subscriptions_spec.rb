# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/criar-assinatura
# https://developer.pagbank.com.br/reference/listar-assinaturas
# https://developer.pagbank.com.br/reference/consultar-assinatura
# https://developer.pagbank.com.br/reference/cancelar-assinatura
# https://developer.pagbank.com.br/reference/listar-faturas-de-assinatura
RSpec.describe PagBankSDK::Resources::Subscriptions do
  let(:id) { 'SUBS_00000000-0000-0000-0000-000000000000' }
  let(:base) { "#{ClientHelpers::BASE}/subscriptions" }
  let(:client) do
    build_client(idempotency_namespace: '00000000-1111-4222-8333-444444444444')
  end
  let(:created) do
    "{\"id\":\"#{id}\",\"reference_id\":\"ref-1\",\"status\":\"ACTIVE\"," \
      '"customer":{"id":"CUST_1"}}'
  end

  def expect_no_request
    expect(a_request(:any, //)).not_to have_been_made
  end

  def page(key, ids, total)
    JSON.generate(key => ids.map { |item| { id: item } }, result_set: { total: })
  end

  describe '#create' do
    let(:payload) do
      { reference_id: 'ref-1', plan: { id: 'PLAN_1' }, customer: { id: 'CUST_1' },
        payment_method: [{ type: 'CREDIT_CARD', card: { security_code: '047' } }] }
    end

    def create(data = payload)
      client.subscriptions.create(data, idempotency_key: 'abc123')
    end

    it 'posts the payload as given and returns a Subscription' do
      stub = stub_request(:post, base).with(
        body: '{"reference_id":"ref-1","plan":{"id":"PLAN_1"},' \
              '"customer":{"id":"CUST_1"},"payment_method":' \
              '[{"type":"CREDIT_CARD","card":{"security_code":"047"}}]}',
        headers: { 'Authorization' => 'Bearer fictitious-token',
                   'Content-Type' => 'application/json', 'idempotency-key' => 'abc123' },
      ).to_return(status: 200, body: created)

      subscription = create

      expect(subscription).to have_attributes(
        id:, reference_id: 'ref-1', status: 'ACTIVE', customer_id: 'CUST_1',
      )
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(
        service: 'subscriptions.create', method: 'POST', endpoint: '/subscriptions',
      )
    end

    it 'keeps the CVV out of the hook, even when echoed' do
      stub_request(:post, base).to_return(
        status: 201, body: "{\"id\":\"#{id}\",\"note\":\"047\"}",
      )

      create

      expect(entries.inspect).not_to include('047')
    end

    # Observed in the sandbox (2026-12-06, issue #61): an INACTIVE plan answers 422, not
    # documented on codigos-de-erros-assinaturas, and nothing is created.
    context 'when the plan is INACTIVE' do
      let(:description) do
        'Its plan has been inactivated. Please check other plans in use.'
      end
      let(:refusal) do
        '{"error_messages":[{"error":"inactivated_plan","description":' \
          '"Its plan has been inactivated. Please check other plans in use.",' \
          '"parameter_name":null}]}'
      end

      before { stub_request(:post, base).to_return(status: 422, body: refusal) }

      it 'raises Unprocessable with the filtered body and errors, and no fields' do
        error = capture_error { create }

        expect(error).to be_an_instance_of(PagBankSDK::Unprocessable)
        expect(error).to have_attributes(
          status: 422, fields: [],
          message: "PagBank request failed (HTTP 422); #{description}"
        )
        expect(error.errors).to eq([{
          'code' => nil, 'error' => 'inactivated_plan', 'parameter_name' => nil,
          'description' => description
        }])
        expect(error.body).to eq(JSON.parse(refusal))
      end

      it 'stays out of ValidationError and inside PagBankSDK::Error' do
        expect { create }.to raise_error(PagBankSDK::Error) { |error|
          expect(error).not_to be_a(PagBankSDK::ValidationError)
        }
      end

      it 'reports the refusal to the hook once, without the CVV or the token' do
        error = capture_error { create }

        expect(entries.size).to eq(1)
        expect(entries.last).to include(
          service: 'subscriptions.create', response_status: 422,
          response_body: JSON.parse(refusal), error_message: error.message
        )
        expect([entries, error.message, error.body, error.errors].inspect)
          .not_to match(/047|fictitious-token/)
      end
    end

    ['', '{}', 'ok', '{"id":""}'].each do |body|
      it "raises InvalidResponse for a 2xx without id: #{body.inspect}" do
        stub_request(:post, base).to_return(status: 200, body:)

        expect { create }.to raise_error(PagBankSDK::InvalidResponse)
      end
    end

    [47, '47', '12345', nil].each do |code|
      card = { card: { security_code: code } }
      {
        'payment_method' => { payment_method: [card] },
        'customer.billing_info' => { customer: { billing_info: [card] } },
      }.each do |where, data|
        it "refuses #{code.inspect} in #{where} before any request" do
          expect { create(data) }.to raise_error(PagBankSDK::InvalidInput) { |error|
            expect(error.message)
              .to eq('security_code must be a String of 3 or 4 digits')
          }
          expect_no_request
        end
      end
    end

    it 'requires an idempotency key' do
      expect { client.subscriptions.create(payload) }.to raise_error(ArgumentError)
      expect_no_request
    end

    it 'refuses a payload that is not a Hash' do
      expect { create([]) }.to raise_error(ArgumentError)
      expect_no_request
    end
  end

  # D-9: the PagBank key does not deduplicate, so the only protection is to look first.
  describe '#create_or_find' do
    let(:payload) do
      { reference_id: 'ref-1', plan: { id: 'PLAN_1' }, customer: { id: 'CUST_1' },
        payment_method: [{ type: 'CREDIT_CARD', card: { security_code: '047' } }] }
    end
    let(:other) { 'SUBS_11111111-1111-1111-1111-111111111111' }

    def create_or_find(data = payload, **)
      client.subscriptions.create_or_find(data, idempotency_key: 'abc123', **)
    end

    def item(subscription_id, reference_id: 'ref-1', customer: 'CUST_1',
      status: 'ACTIVE')
      { id: subscription_id, reference_id:, status:, customer: { id: customer } }
    end

    # The filter goes on every page (P-22): a stub without it does not match.
    def stub_listing(items, offset: 0, total: items.size, reference_id: 'ref-1')
      stub_request(:get, base)
        .with(query: { reference_id:, offset: offset.to_s, limit: '100' })
        .to_return(body: JSON.generate(subscriptions: items, result_set: { total: }))
    end

    def stub_create(**)
      stub_request(:post, base).to_return(status: 201, body: created, **)
    end

    context 'when no subscription carries the reference_id' do
      it 'lists first and then posts once, with the key' do
        stub_listing([item(other, reference_id: 'ref-2')])
        stub = stub_create

        result = create_or_find

        expect(result).to be_created
        expect(result.subscription).to have_attributes(id:, reference_id: 'ref-1')
        expect(stub.with(headers: { 'idempotency-key' => 'abc123' }))
          .to have_been_requested.once
        expect(entries.map { |entry| [entry[:service], entry[:method]] })
          .to eq([['subscriptions.reconcile', 'GET'], ['subscriptions.create', 'POST']])
      end

      # Issue #66: an INACTIVE plan is a refusal, so the POST is not repeated.
      it 'raises Unprocessable once when the plan is INACTIVE' do
        stub_listing([])
        stub = stub_create(status: 422,
          body: '{"error_messages":[{"error":"inactivated_plan","parameter_name":null}]}')

        expect { create_or_find }.to raise_error(PagBankSDK::Unprocessable) { |error|
          expect(error.errors.map { |m| m['error'] }).to eq(['inactivated_plan'])
        }
        expect(stub).to have_been_requested.once
      end

      # The PagBank filter matches any reference_id that contains the value (P-22).
      it 'matches the reference_id exactly, whatever else the filter returns' do
        stub_listing([item(other, reference_id: 'REF-1'),
                      item("#{other}2", reference_id: 'ref-10'),
                      item("#{other}3", reference_id: 'xref-1')], total: 3)
        stub = stub_create

        expect(create_or_find).to be_created
        expect(stub).to have_been_requested.once
      end

      it 'asks only for the reference_id of the payload, 100 per page' do
        stub_listing([])
        stub_create

        create_or_find

        expect(WebMock).to have_requested(:get, base)
          .with(query: { reference_id: 'ref-1', offset: '0', limit: '100' }).once
      end

      it 'takes a payload with String keys' do
        stub_listing([])
        stub_create

        expect(create_or_find(JSON.parse(JSON.generate(payload)))).to be_created
      end
    end

    context 'when one subscription carries it, of the same customer' do
      it 'returns it, whatever its status, and sends nothing' do
        stub_listing([item(id, status: 'CANCELED')])

        result = create_or_find

        expect(result).not_to be_created
        expect(result.subscription).to have_attributes(id:, status: 'CANCELED')
        expect(a_request(:post, base)).not_to have_been_made
      end

      it 'finds it on a later page' do
        ids = (1..100).map { |n| "SUBS_#{n}" }
        stub_listing(ids.map { |sid| item(sid, reference_id: 'ref-x') }, total: 101)
        stub_listing([item(id)], offset: 1, total: 101)

        expect(create_or_find).not_to be_created
        expect(a_request(:post, base)).not_to have_been_made
      end
    end

    context 'when the match is not the one asked for' do
      it 'raises for a subscription of another customer' do
        stub_listing([item(id, customer: 'CUST_2')])

        expect { create_or_find }.to raise_error(PagBankSDK::AmbiguousSubscription) { |e|
          expect(e.ids).to eq([id])
          expect(e.message).to eq(
            'a subscription with this reference_id belongs to another customer',
          )
        }
        expect(a_request(:post, base)).not_to have_been_made
      end

      it 'raises for a match without a customer' do
        stub_listing([{ id:, reference_id: 'ref-1', status: 'ACTIVE' }])

        expect { create_or_find }.to raise_error(PagBankSDK::AmbiguousSubscription)
        expect(a_request(:post, base)).not_to have_been_made
      end

      it 'raises for more than one, with the ids and without the reference_id' do
        stub_listing([item(id), item(other, status: 'CANCELED')])

        expect { create_or_find }.to raise_error(PagBankSDK::AmbiguousSubscription) { |e|
          expect(e.ids).to eq([id, other])
          expect(e.message).to eq('2 subscriptions already carry this reference_id')
          expect(e).to be_a(PagBankSDK::Error)
        }
        expect(a_request(:post, base)).not_to have_been_made
      end
    end

    context 'when the listing cannot be trusted' do
      it 'raises IncompleteListing and creates nothing' do
        stub_listing([item('SUBS_1', reference_id: 'ref-2')], total: 2)
        stub_listing([], offset: 1, total: 2)

        expect { create_or_find }.to raise_error(PagBankSDK::IncompleteListing)
        expect(a_request(:post, base)).not_to have_been_made
      end

      it 'raises the error of a filter the PagBank refuses and creates nothing' do
        refusal = '{"error_messages":[{"error":"invalid_parameter",' \
                  '"parameter_name":"reference_id"}]}'
        stub_request(:get, base).with(query: hash_including(reference_id: 'ref-1'))
                                .to_return(status: 400, body: refusal)

        expect { create_or_find }.to raise_error(PagBankSDK::ValidationError)
        expect(a_request(:post, base)).not_to have_been_made
      end

      it 'raises the listing error and creates nothing' do
        stub_request(:get, base).with(query: hash_including({})).to_return(status: 500)

        expect { create_or_find }.to raise_error(PagBankSDK::ServerError)
        expect(a_request(:post, base)).not_to have_been_made
      end

      it 'does not repeat a listing that timed out' do
        stub = stub_request(:get, base).with(query: hash_including({})).to_timeout

        expect { create_or_find }.to raise_error(PagBankSDK::NetworkError)
        expect(stub).to have_been_requested.once
        expect(a_request(:post, base)).not_to have_been_made
      end
    end

    context 'when the creation fails' do
      before { stub_listing([]) }

      it 'raises NetworkError after a single post' do
        stub = stub_request(:post, base).to_timeout

        expect { create_or_find }.to raise_error(PagBankSDK::NetworkError)
        expect(stub).to have_been_requested.once
      end

      it 'raises ServerError after a single post' do
        stub = stub_request(:post, base).to_return(status: 503)

        expect { create_or_find }.to raise_error(PagBankSDK::ServerError)
        expect(stub).to have_been_requested.once
      end

      it 'raises InvalidResponse after a single post' do
        stub = stub_request(:post, base).to_return(status: 200, body: '{}')

        expect { create_or_find }.to raise_error(PagBankSDK::InvalidResponse)
        expect(stub).to have_been_requested.once
      end
    end

    context 'when the input is wrong' do
      [nil, '', ' ', 65, 'a' * 66].each do |reference_id|
        it "refuses the reference_id #{reference_id.inspect[0, 12]} before any request" do
          expect { create_or_find(payload.merge(reference_id:)) }
            .to raise_error(PagBankSDK::InvalidInput, /reference_id/)
          expect_no_request
        end
      end

      it 'takes a reference_id of 65 characters' do
        stub_listing([], reference_id: 'a' * 65)
        stub_create

        expect(create_or_find(payload.merge(reference_id: 'a' * 65))).to be_created
      end

      [nil, {}, { id: '' }, { id: 7 }, 'CUST_1'].each do |customer|
        it "refuses the customer #{customer.inspect} before any request" do
          expect { create_or_find(payload.merge(customer:)) }
            .to raise_error(PagBankSDK::InvalidInput, /customer\.id/)
          expect_no_request
        end
      end

      [47, '12345'].each do |code|
        it "refuses the security_code #{code.inspect} before any request" do
          card = { card: { security_code: code } }

          expect { create_or_find(payload.merge(payment_method: [card])) }
            .to raise_error(PagBankSDK::InvalidInput, /security_code/)
          expect_no_request
        end
      end

      it 'requires an idempotency key before any request' do
        expect { client.subscriptions.create_or_find(payload) }
          .to raise_error(ArgumentError)
        expect_no_request
      end

      it 'refuses a payload that is not a Hash before any request' do
        expect { create_or_find([]) }.to raise_error(ArgumentError)
        expect_no_request
      end

      it 'refuses a payload that cannot be encoded before any request' do
        expect { create_or_find(payload.merge(note: "\xFF".b)) }
          .to raise_error(PagBankSDK::InvalidInput, 'payload cannot be encoded as JSON')
        expect_no_request
      end
    end
  end

  describe '#find' do
    it 'gets the subscription by its encoded id' do
      stub = stub_request(:get, "#{base}/a%2Fb")
             .with(headers: { 'Authorization' => 'Bearer fictitious-token' })
             .to_return(body: created)

      expect(client.subscriptions.find('a/b').id).to eq(id)
      expect(stub).to have_been_requested.once
      expect(entries.last).to include(endpoint: '/subscriptions/{id}')
    end

    it 'raises NotFound for the observed 404' do
      stub_request(:get, "#{base}/#{id}").to_return(
        status: 404,
        body: '{"error_messages":[{"error":"subscription_not_found",' \
              '"parameter_name":"subscription_id"}]}',
      )

      expect { client.subscriptions.find(id) }.to raise_error(PagBankSDK::NotFound)
    end

    it 'raises InvalidResponse for a 2xx without id' do
      stub_request(:get, "#{base}/#{id}").to_return(body: '{}')

      expect { client.subscriptions.find(id) }
        .to raise_error(PagBankSDK::InvalidResponse)
    end

    ['', '.', '..', nil].each do |invalid|
      it "refuses the id #{invalid.inspect} before any request" do
        expect { client.subscriptions.find(invalid) }.to raise_error(ArgumentError)
        expect_no_request
      end
    end
  end

  describe 'listing' do
    def stub_page(offset, ids, total)
      stub_request(:get, base).with(query: { offset: offset.to_s, limit: '100' })
                              .to_return(body: page('subscriptions', ids, total))
    end

    it 'follows the pages by page number' do
      ids = (1..100).map { |n| "SUBS_#{n}" }
      stub_page(0, ids, 101)
      second = stub_page(1, ['SUBS_101'], 101)

      all = client.subscriptions.all

      expect(all.map(&:id)).to eq(ids + ['SUBS_101'])
      expect(all).to all(be_a(PagBankSDK::Subscription))
      expect(second).to have_been_requested.once
    end

    it 'raises instead of returning a part of the list' do
      stub_page(0, ['SUBS_1'], 2)
      stub_page(1, [], 2)

      expect { client.subscriptions.all }.to raise_error(PagBankSDK::IncompleteListing)
    end

    it 'gives each as an Enumerator' do
      stub_page(0, ['SUBS_1'], 1)

      expect(client.subscriptions.each.map(&:id)).to eq(['SUBS_1'])
    end
  end

  describe '#cancel' do
    let(:url) { "#{base}/#{id}/cancel" }

    it 'puts without body' do
      vector = '16092672c24950fe9cd39e54923ec3f8'
      stub = stub_request(:put, url).with(headers: { 'idempotency-key' => vector })

      client.subscriptions.cancel(id, idempotency: ['cancel', id])

      expect(stub).to have_been_requested.once
      expect(WebMock).to(have_requested(:put, url)
        .with { |request| request.body.to_s.empty? })
    end

    ['', '{}', 'ok'].each do |body|
      it "succeeds on a 2xx with #{body.inspect}" do
        stub_request(:put, url).to_return(status: 200, body:)

        subscription = client.subscriptions.cancel(id, idempotency_key: 'abc')

        expect(subscription).to be_a(PagBankSDK::Subscription)
        expect(subscription.id).to be_nil
      end
    end

    it 'takes a key of up to 64 characters' do
      stub_request(:put, url)

      client.subscriptions.cancel(id, idempotency_key: 'a' * 64)

      expect { client.subscriptions.cancel(id, idempotency_key: 'a' * 65) }
        .to raise_error(ArgumentError)
      expect(a_request(:put, url)).to have_been_made.once
    end

    it 'requires an idempotency key' do
      expect { client.subscriptions.cancel(id) }.to raise_error(ArgumentError)
      expect_no_request
    end
  end

  describe '#invoices' do
    let(:url) { "#{base}/#{id}/invoices" }

    def stub_page(offset, ids, total)
      stub_request(:get, url).with(query: { offset: offset.to_s, limit: '100' })
                             .to_return(body: page('invoices', ids, total))
    end

    it 'returns every invoice, page by page' do
      stub_page(0, ['INVO_1'], 2)
      stub_page(1, ['INVO_2'], 2)

      invoices = client.subscriptions.invoices(id)

      expect(invoices.map(&:id)).to eq(%w[INVO_1 INVO_2])
      expect(invoices).to all(be_a(PagBankSDK::Invoice))
      expect(entries.last).to include(endpoint: '/subscriptions/{id}/invoices')
    end

    ['{}', '{"result_set":{"total":0}}', '{"invoices":null}'].each do |body|
      it "never reads #{body} as an empty list" do
        stub_request(:get, url).with(query: hash_including({})).to_return(body:)

        expect { client.subscriptions.invoices(id) }
          .to raise_error(PagBankSDK::IncompleteListing)
      end
    end
  end
end
