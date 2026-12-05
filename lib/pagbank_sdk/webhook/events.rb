# frozen_string_literal: true

module PagBankSDK
  module Webhook
    # Event names. A name not listed here is not an error.
    # https://developer.pagbank.com.br/reference/webhooks-assinaturas
    module Events
      ALL = [
        PLAN_CREATED = 'plan.created',
        PLAN_UPDATED = 'plan.updated',
        PLAN_ACTIVATED = 'plan.activated',
        PLAN_INACTIVATED = 'plan.inactivated',
        COUPON_CREATED = 'coupon.created',
        COUPON_ACTIVATED = 'coupon.activated',
        COUPON_INACTIVATED = 'coupon.inactivated',
        CUSTOMER_CREATED = 'customer.created',
        CUSTOMER_UPDATED = 'customer.updated',
        CUSTOMER_BILLING_INFO_UPDATED = 'customer.billing_info.updated',
        SUBSCRIPTION_INITIAL = 'subscription.initial',
        SUBSCRIPTION_UPDATED = 'subscription.updated',
        SUBSCRIPTION_ACTIVATED = 'subscription.activated',
        SUBSCRIPTION_SUSPENDED = 'subscription.suspended',
        SUBSCRIPTION_RECURRENCE = 'subscription.recurrence',
        SUBSCRIPTION_EXPIRED = 'subscription.expired',
        SUBSCRIPTION_CANCELED = 'subscription.canceled',
        SUBSCRIPTION_MIGRATED = 'subscription.migrated',
        REFUND_CREATED = 'refund.created',
      ].freeze
    end
  end
end
