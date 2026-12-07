# frozen_string_literal: true

module PagBankSDK
  # What `plans.create_or_find` did. `created?` is false when the plan was already there:
  # nothing was sent to create it, and it may be INACTIVE.
  PlanResult = Data.define(:plan, :created) do
    def created?
      created
    end
  end
end
