# frozen_string_literal: true

# https://developer.pagbank.com.br/docs/chaves-publicas-e-de-idempotencia
RSpec.describe PagBankSDK::IdempotencyKey do
  let(:namespace) { '00000000-1111-4222-8333-444444444444' }

  # Literal vectors of docs/ESPECIFICACAO.md §6.
  {
    [1, 'blob-ficticio'] => '11f6960c986d5787b08f01bc43e38b0d',
    [1, 'CUST_00000000-0000-0000-0000-000000000000'] =>
      'f39bfd24e539576cb2617f4c62c97563',
    %w[cancel SUBS_00000000-0000-0000-0000-000000000000] =>
      '16092672c24950fe9cd39e54923ec3f8',
    %w[refund PAYM_00000000-0000-0000-0000-000000000000] =>
      '727e1f5a3eb55a1aa6b5b73c6f061f9d',
  }.each do |parts, key|
    it "derives #{key}" do
      expect(described_class.for(namespace, *parts)).to eq(key)
    end
  end

  it 'joins parts in different encodings' do
    expect(described_class.for(namespace, 'ç', 'ç'.b))
      .to eq(described_class.for(namespace, 'ç:ç'))
  end

  [[], [nil], [''], [1, nil], ['a', '']].each do |parts|
    it "refuses the parts #{parts.inspect}" do
      expect { described_class.for(namespace, *parts) }.to raise_error(ArgumentError)
    end
  end

  [nil, '', 'not-a-uuid', '00000000111142228333444444444444'].each do |invalid|
    it "refuses the namespace #{invalid.inspect}" do
      expect { described_class.for(invalid, 'a') }.to raise_error(ArgumentError)
    end
  end

  it 'makes the client refuse an invalid namespace' do
    expect { build_client(idempotency_namespace: 'x') }.to raise_error(ArgumentError)
  end

  describe '.resolve' do
    def resolve(**)
      described_class.resolve(namespace:, **)
    end

    it 'derives from parts' do
      expect(resolve(parts: [1, 'blob-ficticio']))
        .to eq('11f6960c986d5787b08f01bc43e38b0d')
    end

    it 'keeps a ready key' do
      expect(resolve(key: 'abc123')).to eq('abc123')
    end

    it 'refuses both' do
      expect { resolve(parts: ['a'], key: 'b') }.to raise_error(ArgumentError, /both/)
    end

    it 'requires one of them unless the key is optional' do
      expect { resolve }.to raise_error(ArgumentError)
      expect(resolve(required: false)).to be_nil
    end

    it 'needs a namespace to derive from parts' do
      expect { described_class.resolve(namespace: nil, parts: ['a']) }
        .to raise_error(ArgumentError)
    end

    ['', 'a-b', "ab\n", 123, 'a' * 201].each do |key|
      it "refuses the ready key #{key.to_s[0, 10].inspect} without echoing it" do
        expect { resolve(key:) }.to raise_error(
          ArgumentError, 'idempotency_key must be 1 to 200 alphanumeric characters'
        )
      end
    end

    it 'honours a shorter maximum length' do
      expect { resolve(key: 'a' * 65, maximum_length: 64) }
        .to raise_error(ArgumentError)
    end
  end

  it 'sends the key in the idempotency-key header' do
    stub = stub_request(:post, "#{ClientHelpers::BASE}/customers")
           .with(headers: { 'idempotency-key' => 'abc123' })
           .to_return(status: 201, body: '{"id":"CUST_1"}')

    create_customer(idempotency_key: 'abc123')

    expect(stub).to have_been_requested
  end
end
