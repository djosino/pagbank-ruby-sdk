# frozen_string_literal: true

module PagBankSDK
  # What `subscriptions.create_or_find` did. `created?` is false when the subscription
  # was already there: nothing was sent to create it.
  SubscriptionResult = Data.define(:subscription, :created) do
    def created?
      created
    end
  end
end
