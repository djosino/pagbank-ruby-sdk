# frozen_string_literal: true

module PagBankSDK
  # One page of a search. It never proves that something does not exist. `total` is
  # `result_set.total`, or nil when the response has none or when it is known not to
  # count the matches (D-8).
  SearchResult = Data.define(:items, :total)
end
