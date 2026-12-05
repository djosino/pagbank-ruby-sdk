# frozen_string_literal: true

require 'json'

# docs/ESPECIFICACAO.md §7, one group per protection, driven through `customers`.
# https://developer.pagbank.com.br/reference/listar-assinantes
RSpec.describe PagBankSDK::Pagination do
  let(:client) { build_client }
  let(:url) { "#{ClientHelpers::BASE}/customers" }

  def customers(range)
    range.map { |number| { id: "CUST_#{number}" } }
  end

  def page(items, total: nil)
    body = { customers: items }
    body[:result_set] = { total: } unless total.nil?
    { status: 200, body: JSON.generate(body) }
  end

  def stub_page(offset, response)
    stub_request(:get, url).with(query: { 'offset' => offset.to_s, 'limit' => '100' })
                           .to_return(response)
  end

  def stub_pages(*responses)
    responses.each_with_index.map { |response, offset| stub_page(offset, response) }
  end

  def ids
    client.customers.all.map(&:id)
  end

  def expect_incomplete(reason)
    expect { client.customers.all }.to raise_error(
      PagBankSDK::IncompleteListing, "incomplete listing: #{reason}"
    )
  end

  describe 'limit 100 and offset as the page number' do
    it 'asks for offset=1, not offset=100, on the second request' do
      first, second = stub_pages(
        page(customers(1..100), total: 101), page(customers(101..101), total: 101)
      )

      expect(ids.size).to eq(101)
      # Read again at the end, to confirm it did not change.
      expect(first).to have_been_requested.twice
      expect(second).to have_been_requested.once
      expect(a_request(:get, url).with(query: hash_including('offset' => '100')))
        .not_to have_been_made
    end
  end

  describe 'deduplication by id' do
    it 'returns an id repeated across pages only once' do
      stub_pages(page(customers(1..2), total: 3),
        page(customers([3, 2]), total: 3))

      expect(ids).to eq(%w[CUST_1 CUST_2 CUST_3])
    end

    it 'does not count the repeated id towards the total' do
      stub_pages(page(customers(1..2), total: 4), page(customers([3, 2]), total: 4),
        page([], total: 4))

      expect_incomplete('empty page before the total')
    end

    [{ name: 'Fulano de Teste' }, { id: '' }, { id: 7 }, 'CUST_1', nil].each do |item|
      it "raises for the item #{item.inspect}, which cannot be deduplicated" do
        stub_pages(page([item], total: 1))

        expect_incomplete('item without id')
      end
    end
  end

  describe 'with result_set.total' do
    it 'stops when the unique ids reach it, without asking for another page' do
      stub_pages(page(customers(1..2), total: 2))

      expect(ids).to eq(%w[CUST_1 CUST_2])
      expect(a_request(:get, url).with(query: hash_including({}))).to have_been_made.once
    end

    it 'accepts an empty listing' do
      stub_pages(page([], total: 0))

      expect(ids).to eq([])
    end

    it 'raises for an empty page before it' do
      stub_pages(page(customers(1..2), total: 3), page([], total: 3))

      expect_incomplete('empty page before the total')
    end

    it 'keeps it when a later page comes without one' do
      stub_pages(page(customers(1..2), total: 3), page([]))

      expect_incomplete('empty page before the total')
    end

    it 'keeps the largest one when a later page shrinks it' do
      stub_pages(page(customers(1..2), total: 4), page(customers(3..3), total: 3),
        page([], total: 3))

      expect_incomplete('empty page before the total')
    end

    ['2', -1, 1.5].each do |total|
      it "raises for the total #{total.inspect}" do
        stub_pages(page(customers(1..2), total:))

        expect_incomplete('unreadable total')
      end
    end
  end

  describe 'total below the items received' do
    [0, 1].each do |total|
      it "raises for total #{total} with two items, yielding none of them" do
        stub_pages(page(customers(1..2), total:))
        seen = []

        expect { client.customers.each { |customer| seen << customer.id } }
          .to raise_error(PagBankSDK::IncompleteListing,
            'incomplete listing: more items than the total')
        expect(seen).to eq([])
      end
    end

    it 'raises when only the empty page brings it' do
      stub_pages(page(customers(1..2)), page([], total: 1))

      expect_incomplete('more items than the total')
    end
  end

  describe 'listing changed while being read' do
    def stub_reads(offset, *pages)
      stub_request(:get, url)
        .with(query: { 'offset' => offset.to_s, 'limit' => '100' })
        .to_return(*pages)
    end

    # A B | C, then A is removed and D added: B C | D, so C is never seen.
    it 'raises when a removal shifted the pages, although the total matches' do
      stub_reads(0, page(customers(1..2), total: 3), page(customers(2..3), total: 3))
      stub_reads(1, page(customers(4..4), total: 3))

      expect_incomplete('listing changed while being read')
    end

    it 'reads again every page but the last' do
      stubs = stub_pages(page(customers(1..1), total: 3),
        page(customers(2..2), total: 3), page(customers(3..3), total: 3))

      expect(ids).to eq(%w[CUST_1 CUST_2 CUST_3])
      expect(stubs[0..1]).to all(have_been_requested.twice)
      expect(stubs[2]).to have_been_requested.once
    end

    it 'raises the error of a failed second read' do
      stub_reads(0, page(customers(1..2), total: 3), { status: 500, body: '' })
      stub_reads(1, page(customers(3..3), total: 3))

      expect { client.customers.all }.to raise_error(PagBankSDK::ServerError)
    end
  end

  describe 'without result_set.total' do
    it 'ends only at an empty page, not at a short one' do
      stubs = stub_pages(page(customers(1..2)), page(customers(3..3)), page([]))

      expect(ids).to eq(%w[CUST_1 CUST_2 CUST_3])
      expect(stubs[0]).to have_been_requested.twice
      expect(stubs[1..]).to all(have_been_requested.once)
    end
  end

  describe 'repeated page' do
    it 'raises when the first id was already seen: the offset was ignored' do
      stub_request(:get, url).with(query: hash_including({}))
                             .to_return(page(customers(1..2), total: 5))

      expect_incomplete('repeated page')
    end
  end

  describe 'more than 500 pages' do
    def stub_numbered_pages(last)
      stub_request(:get, url).with(query: hash_including({})).to_return do |request|
        offset = Integer(request.uri.query_values['offset'])
        page(offset < last ? customers([offset]) : [])
      end
    end

    let(:client) { PagBankSDK::Client.new(token: 'x-token', environment: :sandbox) }

    it 'accepts 500 pages followed by the empty one' do
      stub_numbered_pages(500)

      expect(ids.size).to eq(500)
    end

    it 'raises at the 501st page and asks for no other' do
      stub_numbered_pages(600)

      expect_incomplete('more than 500 pages')
      expect(a_request(:get, url).with(query: hash_including({})))
        .to have_been_made.times(501)
    end
  end

  describe 'missing list' do
    ['{}', '[]', '{"customers":null}', '{"customers":{}}', '{"customers":"CUST_1"}',
     '{"subscriptions":[]}'].each do |body|
      it "raises for #{body}" do
        stub_pages({ status: 200, body: })

        expect_incomplete('no customers list in the response')
      end
    end
  end

  describe 'failed request' do
    {
      302 => PagBankSDK::Error, 400 => PagBankSDK::ValidationError,
      401 => PagBankSDK::Unauthorized, 404 => PagBankSDK::NotFound,
      500 => PagBankSDK::ServerError
    }.each do |status, error|
      it "raises #{error} for HTTP #{status} on the second page, with no list" do
        stub_pages(page(customers(1..2), total: 3), { status:, body: '{}' })

        expect { client.customers.all }.to raise_error(error)
      end
    end

    it 'raises InvalidResponse for an unreadable 2xx' do
      stub_pages(page(customers(1..2), total: 3), { status: 200, body: '<html>' })

      expect { client.customers.all }.to raise_error(PagBankSDK::InvalidResponse)
    end

    it 'raises NetworkError for a timeout, without retrying' do
      stub_pages(page(customers(1..2), total: 3))
      second = stub_request(:get, url).with(query: { 'offset' => '1', 'limit' => '100' })
                                      .to_timeout

      expect { client.customers.all }.to raise_error(PagBankSDK::NetworkError)
      expect(second).to have_been_requested.once
    end
  end

  describe 'each' do
    it 'yields the earlier pages and raises where all would' do
      stub_pages(page(customers(1..2), total: 3), page([], total: 3))
      seen = []

      expect { client.customers.each { |customer| seen << customer.id } }
        .to raise_error(PagBankSDK::IncompleteListing)
      expect(seen).to eq(%w[CUST_1 CUST_2])
    end

    it 'is lazy and starts over on every iteration' do
      first = stub_page(0, page(customers(1..2), total: 3))
      listing = client.customers.each

      expect(first).not_to have_been_requested
      2.times { expect(listing.first.id).to eq('CUST_1') }
      expect(first).to have_been_requested.twice
    end
  end
end
