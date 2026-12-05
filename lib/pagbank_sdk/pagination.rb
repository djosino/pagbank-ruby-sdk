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
    # page without it, or a shrinking one, does not end the listing early.
    Progress = Struct.new(:ids, :total) do
      def complete?
        !total.nil? && ids.size >= total
      end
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
      progress = Progress.new({}, nil)
      # One extra request: without a total, only an empty page ends the listing.
      (0..MAXIMUM_PAGES).each do |offset|
        body = @fetch.call({ offset:, limit: LIMIT })
        items = page_items(body)
        progress.total = largest_total(progress.total, body)
        return finish(progress) if items.empty?

        incomplete("more than #{MAXIMUM_PAGES} pages") if offset == MAXIMUM_PAGES
        new_items(items, progress).each(&block)
        return self if progress.complete?
      end
    end

    private

    def page_items(body)
      items = body[@key] if body.is_a?(Hash)
      incomplete("no #{@key} list in the response") unless items.is_a?(Array)
      # Without an id an item cannot be told apart from another.
      incomplete('item without id') unless items.all? { |item| id?(item) }
      items
    end

    def id?(item)
      item.is_a?(Hash) && item['id'].is_a?(String) && !item['id'].empty?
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

      items.reject do |item|
        seen = progress.ids.key?(item['id'])
        progress.ids[item['id']] = true
        seen
      end
    end

    def finish(progress)
      return self if progress.total.nil? || progress.complete?

      incomplete('empty page before the total')
    end

    def incomplete(reason)
      raise IncompleteListing, "incomplete listing: #{reason}"
    end
  end
end
