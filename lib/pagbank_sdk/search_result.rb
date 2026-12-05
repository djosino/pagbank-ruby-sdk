# frozen_string_literal: true

module PagBankSDK
  # One page of a search. It never proves that something does not exist. `total` is
  # `result_set.total`, or nil when the response has none.
  SearchResult = Data.define(:items, :total)
end
