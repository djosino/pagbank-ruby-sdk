# frozen_string_literal: true

require 'pagbank_sdk/record'
require 'pagbank_sdk/status'

module PagBankSDK
  module Webhook
    # One notification. The page documents `env`, `event`, `resource` and `links`; the
    # sandbox delivered `env` "sandbox" (not "qa"), `links` inside `resource` only and,
    # in `customer.billing_info.updated`, a `date` (D-4, issue #58). The identifier is
    # `resource.id`. A field that is absent or has another shape reads as nil.
    # https://developer.pagbank.com.br/reference/webhooks-assinaturas
    class Event < Record
      def event
        string('event')
      end

      def env
        string('env')
      end

      def resource
        value = read(['resource'])
        value if value.is_a?(Hash)
      end

      def resource_id
        string('resource', 'id')
      end

      def reference_id
        string('resource', 'reference_id')
      end

      def customer_id
        string('resource', 'customer', 'id')
      end

      # `subscription.initial` also arrives for a denied first charge (D-5) and again for
      # each automatic retry of it, with the payments accumulated (issue #58).
      # https://developer.pagbank.com.br/reference/webhooks-assinaturas
      # The documented example has no `current_invoice`; the sandbox sent
      # `current_invoice.payments[].status` APPROVED with ACTIVE, and DENIED with OVERDUE
      # (P-16, issue #58).
      def initial_payment_approved?
        return false unless event == Events::SUBSCRIPTION_INITIAL
        return false unless read(%w[resource status]) == Status::Subscription::ACTIVE

        payments = read(%w[resource current_invoice payments])
        payments.is_a?(Array) &&
          payments.any? { |item| item.is_a?(Hash) && item['status'] == 'APPROVED' }
      end

      # `resource` carries personal and card data.
      def inspect
        "#<#{self.class.name} event=#{event.inspect} env=#{env.inspect} " \
          "resource_id=#{resource_id.inspect}>"
      end

      private

      # Only Strings, so a malformed payload cannot leak an object through `inspect`.
      def string(*path)
        value = read(path)
        value if value.is_a?(String)
      end
    end
  end
end
