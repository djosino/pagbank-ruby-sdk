# frozen_string_literal: true

# https://developer.pagbank.com.br/reference/criar-plano
# https://developer.pagbank.com.br/reference/objeto-plano
# https://developer.pagbank.com.br/reference/listar-planos
RSpec.describe PagBankSDK::Resources::Plans do
  let(:url) { "#{ClientHelpers::BASE}/plans" }
  let(:fixture) { File.read(RepoRoot.fixture('plan.json')) }
  let(:payload) do
    { name: 'Plano Ficticio', amount: { value: 150_099, currency: 'BRL' } }
  end
  let(:namespace) { '00000000-1111-4222-8333-444444444444' }

  def create(**)
    build_client.plans.create(payload, **)
  end

  it 'posts the payload with the API names and returns a Plan' do
    stub = stub_request(:post, url).with(
      body: '{"name":"Plano Ficticio","amount":{"value":150099,"currency":"BRL"}}',
      headers: { 'Authorization' => 'Bearer fictitious-token',
                 'Content-Type' => 'application/json' },
    ).to_return(status: 200, body: fixture)

    plan = create(context: { local_id: 7 })

    expect(plan).to be_a(PagBankSDK::Plan)
    expect(plan.id).to eq('PLAN_00000000-0000-0000-0000-000000000000')
    expect(stub).to have_been_requested.once
    expect(entries.last).to include(
      service: 'plans.create', method: 'POST', endpoint: '/plans', path: '/plans',
      idempotency_key: nil, context: { local_id: 7 }
    )
  end

  it 'sends no idempotency key unless asked' do
    stub_request(:post, url).to_return(body: fixture)

    create

    expect(WebMock).to(have_requested(:post, url).with do |request|
      !request.headers.key?('Idempotency-Key')
    end)
  end

  it 'sends a ready key' do
    stub = stub_request(:post, url).with(headers: { 'idempotency-key' => 'abc123' })
                                   .to_return(body: fixture)

    create(idempotency_key: 'abc123')

    expect(stub).to have_been_requested
  end

  it 'derives the key from the parts' do
    vector = '11f6960c986d5787b08f01bc43e38b0d'
    stub = stub_request(:post, url).with(headers: { 'idempotency-key' => vector })
                                   .to_return(body: fixture)

    build_client(idempotency_namespace: namespace)
      .plans.create(payload, idempotency: [1, 'blob-ficticio'])

    expect(stub).to have_been_requested
  end

  it 'refuses both kinds of key before any request' do
    expect { create(idempotency: ['a'], idempotency_key: 'abc') }
      .to raise_error(ArgumentError)
    expect(a_request(:any, //)).not_to have_been_made
  end

  [nil, [], 'name=x'].each do |invalid|
    it "refuses the payload #{invalid.inspect} before any request" do
      expect { build_client.plans.create(invalid) }.to raise_error(ArgumentError)
      expect(a_request(:any, //)).not_to have_been_made
    end
  end

  ['{}', '', '{"id":""}'].each do |body|
    it "raises InvalidResponse for a 2xx without id: #{body.inspect}" do
      stub_request(:post, url).to_return(status: 200, body:)

      expect { create }.to raise_error(PagBankSDK::InvalidResponse)
    end
  end

  it 'raises the typed error of a refusal' do
    stub_request(:post, url).to_return(
      status: 400,
      body: '{"error_messages":[{"error":"invalid_parameter",' \
            '"parameter_name":"amount.value"}]}',
    )

    expect { create }.to raise_error(PagBankSDK::ValidationError) { |error|
      expect(error.fields).to eq(['amount'])
    }
  end

  # D-9: the PagBank key does not deduplicate, so the only protection is to look first.
  # Shapes of the listing from the issue #61 measurement (docs/PENDENCIAS-PAGBANK.md).
  describe '#create_or_find' do
    let(:id) { 'PLAN_00000000-0000-0000-0000-000000000000' }
    let(:other) { 'PLAN_11111111-1111-1111-1111-111111111111' }
    let(:payload) do
      { reference_id: 'plano-ficticio', name: 'Plano Ficticio',
        amount: { value: 150_099, currency: 'BRL' },
        interval: { unit: 'MONTH', length: 1 } }
    end

    def expect_no_request
      expect(a_request(:any, //)).not_to have_been_made
    end

    def create_or_find(data = payload, **)
      build_client.plans.create_or_find(data, idempotency_key: 'abc123', **)
    end

    def item(plan_id, reference_id: 'plano-ficticio', status: 'ACTIVE', value: 150_099,
      interval: { unit: 'MONTH', length: 1 })
      { id: plan_id, reference_id:, status:, name: 'Plano Ficticio',
        amount: { value:, currency: 'BRL' }, interval: }
    end

    # The filter goes on every page (P-22): a stub without it does not match.
    def stub_listing(items, offset: 0, total: items.size, reference_id: 'plano-ficticio')
      stub_request(:get, url)
        .with(query: { reference_id:, offset: offset.to_s, limit: '100' })
        .to_return(body: JSON.generate(plans: items, result_set: { total: }))
    end

    def stub_create(**)
      stub_request(:post, url).to_return(status: 201, body: fixture, **)
    end

    context 'when no plan carries the reference_id' do
      it 'lists first and then posts once, with the key' do
        stub_listing([item(other, reference_id: 'plano-outro')])
        stub = stub_create

        result = create_or_find

        expect(result).to be_created
        expect(result.plan).to have_attributes(id:, reference_id: 'plano-ficticio')
        expect(stub.with(headers: { 'idempotency-key' => 'abc123' }))
          .to have_been_requested.once
        expect(entries.map { |entry| [entry[:service], entry[:method]] })
          .to eq([['plans.reconcile', 'GET'], ['plans.create', 'POST']])
      end

      # The PagBank filter matches any reference_id that contains the value (P-22).
      it 'matches the reference_id exactly, whatever else the filter returns' do
        stub_listing([item(other, reference_id: 'PLANO-FICTICIO'),
                      item("#{other}2", reference_id: 'plano-ficticio-2'),
                      item("#{other}3", reference_id: 'xplano-ficticio')], total: 3)
        stub = stub_create

        expect(create_or_find).to be_created
        expect(stub).to have_been_requested.once
      end

      it 'sends no idempotency key unless asked, as create' do
        stub_listing([])
        stub_create

        expect(build_client.plans.create_or_find(payload)).to be_created
        expect(WebMock).to(have_requested(:post, url).with do |request|
          !request.headers.key?('Idempotency-Key')
        end)
      end

      it 'takes a payload with String keys' do
        stub_listing([])
        stub_create

        expect(create_or_find(JSON.parse(JSON.generate(payload)))).to be_created
      end

      # Observed in the sandbox: the POST refuses `.` with a 400 before creating, and
      # the filter answers such a value with an empty list, not a 400.
      it 'leaves a reference_id the PagBank refuses to the 400 of the post' do
        stub_listing([], reference_id: 'plano.ficticio')
        stub = stub_create(status: 400, body: '{"error_messages":[{"error":' \
                                              '"invalid_parameter","parameter_name":' \
                                              '"reference_id"}]}')

        expect { create_or_find(payload.merge(reference_id: 'plano.ficticio')) }
          .to raise_error(PagBankSDK::ValidationError)
        expect(stub).to have_been_requested.once
      end
    end

    context 'when one plan carries it, with the same amount and interval' do
      it 'returns it even when INACTIVE, and sends nothing' do
        stub_listing([item(id, status: 'INACTIVE')])

        result = create_or_find

        expect(result).not_to be_created
        expect(result.plan).to have_attributes(id:, status: 'INACTIVE',
          amount_cents: 150_099)
        expect(a_request(:post, url)).not_to have_been_made
      end

      it 'finds it on a later page, with the filter on every page' do
        ids = (1..100).map { |n| "PLAN_#{n}" }
        stub_listing(ids.map { |pid| item(pid, reference_id: 'plano-ficticio-x') },
          total: 101)
        stub_listing([item(id)], offset: 1, total: 101)

        expect(create_or_find).not_to be_created
        expect(a_request(:post, url)).not_to have_been_made
      end

      # [ASSUMPTION https://developer.pagbank.com.br/reference/criar-plano] P-24
      it 'reads an omitted interval as MONTH and 1, the defaults of the page' do
        stub_listing([item(id)])

        expect(create_or_find(payload.except(:interval))).not_to be_created
        expect(create_or_find(payload.merge(interval: { unit: 'MONTH' })))
          .not_to be_created
      end

      it 'ignores a different name' do
        stub_listing([item(id)])

        expect(create_or_find(payload.merge(name: 'Outro Nome'))).not_to be_created
      end
    end

    context 'when the match is not the one asked for' do
      {
        'another amount' => { value: 150_100 },
        'another interval unit' => { interval: { unit: 'YEAR', length: 1 } },
        'another interval length' => { interval: { unit: 'MONTH', length: 2 } },
        'no interval' => { interval: nil },
        'no amount' => { value: nil },
      }.each do |what, changes|
        it "raises for a plan with #{what}" do
          stub_listing([item(id, **changes)])

          expect { create_or_find }.to raise_error(PagBankSDK::AmbiguousPlan) { |e|
            expect(e.ids).to eq([id])
            expect(e.message)
              .to eq('a plan with this reference_id has another amount or interval')
          }
          expect(a_request(:post, url)).not_to have_been_made
        end
      end

      it 'raises for more than one, with the ids and without the reference_id' do
        stub_listing([item(id), item(other, status: 'INACTIVE')])

        expect { create_or_find }.to raise_error(PagBankSDK::AmbiguousPlan) { |e|
          expect(e.ids).to eq([id, other])
          expect(e.message).to eq('2 plans already carry this reference_id')
          expect(e).to be_a(PagBankSDK::AmbiguousMatch)
        }
        expect(a_request(:post, url)).not_to have_been_made
      end
    end

    context 'when the listing cannot be trusted' do
      it 'raises IncompleteListing and creates nothing' do
        stub_listing([item('PLAN_1', reference_id: 'plano-outro')], total: 2)
        stub_listing([], offset: 1, total: 2)

        expect { create_or_find }.to raise_error(PagBankSDK::IncompleteListing)
        expect(a_request(:post, url)).not_to have_been_made
      end

      it 'raises the listing error and creates nothing' do
        stub_request(:get, url).with(query: hash_including({})).to_return(status: 500)

        expect { create_or_find }.to raise_error(PagBankSDK::ServerError)
        expect(a_request(:post, url)).not_to have_been_made
      end

      it 'does not repeat a listing that timed out' do
        stub = stub_request(:get, url).with(query: hash_including({})).to_timeout

        expect { create_or_find }.to raise_error(PagBankSDK::NetworkError)
        expect(stub).to have_been_requested.once
        expect(a_request(:post, url)).not_to have_been_made
      end
    end

    context 'when the creation fails' do
      it 'raises NetworkError after a single post' do
        stub_listing([])
        stub = stub_request(:post, url).to_timeout

        expect { create_or_find }.to raise_error(PagBankSDK::NetworkError)
        expect(stub).to have_been_requested.once
      end

      # Observed in the sandbox (P-21): after a timeout in which the PagBank created the
      # plan, the first listing afterwards already had it.
      it 'finds, on the retry, the plan a timed out post created' do
        stub_request(:get, url)
          .with(query: { reference_id: 'plano-ficticio', offset: '0', limit: '100' })
          .to_return(body: JSON.generate(plans: [], result_set: { total: 0 }))
          .then.to_return(body: JSON.generate(plans: [item(id)],
            result_set: { total: 1 }))
        stub = stub_request(:post, url).to_timeout

        expect { create_or_find }.to raise_error(PagBankSDK::NetworkError)
        result = create_or_find

        expect(result).not_to be_created
        expect(result.plan.id).to eq(id)
        expect(stub).to have_been_requested.once
      end
    end

    context 'when the input is wrong' do
      [nil, '', ' ', 65, 'a' * 66].each do |reference_id|
        it "refuses the reference_id #{reference_id.inspect[0, 12]} before any request" do
          expect { create_or_find(payload.merge(reference_id:)) }
            .to raise_error(PagBankSDK::InvalidInput,
              'reference_id must be a non-blank String of up to 65 characters')
          expect_no_request
        end
      end

      it 'takes a reference_id of 65 characters' do
        stub_listing([], reference_id: 'a' * 65)
        stub_create

        expect(create_or_find(payload.merge(reference_id: 'a' * 65))).to be_created
      end

      [nil, {}, { value: '150099' }, { value: 1500.99 }, 150_099].each do |amount|
        it "refuses the amount #{amount.inspect} before any request" do
          expect { create_or_find(payload.merge(amount:)) }
            .to raise_error(PagBankSDK::InvalidInput, 'amount.value must be an Integer')
          expect_no_request
        end
      end

      ['MONTH', [], nil].each do |interval|
        it "refuses the interval #{interval.inspect} before any request" do
          expect { create_or_find(payload.merge(interval:)) }
            .to raise_error(PagBankSDK::InvalidInput, 'interval must be an object')
          expect_no_request
        end
      end

      it 'refuses both kinds of key before any request' do
        expect { create_or_find(idempotency: ['a']) }.to raise_error(ArgumentError)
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
end
