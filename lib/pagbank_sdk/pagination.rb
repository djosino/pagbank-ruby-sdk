# frozen_string_literal: true

require 'pagbank_sdk/errors'

module PagBankSDK
  # Walks a whole listing or raises (docs/ESPECIFICACAO.md §7): a partial list could
  # make an existing record look absent. `offset` is the page number (D-6).
  # https://developer.pagbank.com.br/reference/listar-assinantes
  class Pagination
    LIMIT = 100
    MAXIMUM_PAGES = 500

    # What one iteration has seen. `total` is the largest one reported, so that a
    # page without it, or a shrinking one, does not end the listing early. `pages`
    # keeps the ids of each page, to read them again at the end.
    Progress = Struct.new(:ids, :total, :pages) do
      def complete?
        !total.nil? && ids.size == total
      end

      # A total below what was received cannot tell where the listing ends.
      def overflow?
        !total.nil? && ids.size > total
      end
    end

    # An item without id cannot be told apart from another.
    def self.id?(item)
      item.is_a?(Hash) && item['id'].is_a?(String) && !item['id'].empty?
    end

    # key:   name of the Array in the body
    # fetch: receives the query of one page and returns the parsed body; it raises on
    #        any failed request
    def initialize(key, &fetch)
      @key = key
      @fetch = fetch
    end

    # Yields each raw item once. Every call starts over from the first page.
    def each(&block)
      progress = Progress.new({}, nil, [])
      # One extra request: without a total, only an empty page ends the listing.
      (0..MAXIMUM_PAGES).each do |offset|
        body = fetch_page(offset)
        items = page_items(body)
        progress.total = largest_total(progress.total, body)
        return finish(progress) if items.empty?

        incomplete("more than #{MAXIMUM_PAGES} pages") if offset == MAXIMUM_PAGES
        fresh = new_items(items, progress)
        check_total(progress)
        fresh.each(&block)
        return confirm(progress) if progress.complete?
      end
    end

    # A listing without pagination, from its one response: raises unless the total
    # proves that every item came.
    # https://developer.pagbank.com.br/reference/listar-pagamento-da-fatura
    def single_page(body)
      items = page_items(body).uniq { |item| item['id'] }
      total = largest_total(nil, body)
      incomplete('no total in the response') if total.nil?
      incomplete('fewer items than the total') if total > items.size
      items
    end

    private

    def fetch_page(offset)
      @fetch.call({ offset:, limit: LIMIT })
    end

    def page_items(body)
      items = body[@key] if body.is_a?(Hash)
      incomplete("no #{@key} list in the response") unless items.is_a?(Array)
      incomplete('item without id') unless items.all? { |item| self.class.id?(item) }
      items
    end

    def largest_total(known, body)
      result_set = body['result_set']
      total = result_set['total'] if result_set.is_a?(Hash)
      return known if total.nil?

      incomplete('unreadable total') unless total.is_a?(Integer) && !total.negative?
      [known, total].compact.max
    end

    def new_items(items, progress)
      incomplete('repeated page') if progress.ids.key?(items.first['id'])
      progress.pages << ids_of(items)

      items.reject do |item|
        seen = progress.ids.key?(item['id'])
        progress.ids[item['id']] = true
        seen
      end
    end

    def ids_of(items)
      items.map { |item| item['id'] }
    end

    def check_total(progress)
      incomplete('more items than the total') if progress.overflow?
    end

    def finish(progress)
      check_total(progress)
      return confirm(progress) if progress.total.nil? || progress.complete?

      incomplete('empty page before the total')
    end

    # A record added or removed during the walk shifts the following pages, and one
    # of them could be skipped with the total still matching. So every page before
    # the last is read again. It narrows the window, it cannot close it.
    def confirm(progress)
      progress.pages[0...-1].each_with_index do |ids, offset|
        next if ids_of(page_items(fetch_page(offset))) == ids

        incomplete('listing changed while being read')
      end
      self
    end

    def incomplete(reason)
      raise IncompleteListing, "incomplete listing: #{reason}"
    end
  end
end
