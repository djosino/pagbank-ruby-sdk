# frozen_string_literal: true

require 'pagbank_sdk/version'
require 'pagbank_sdk/errors'
require 'pagbank_sdk/client'
require 'pagbank_sdk/connect'
require 'pagbank_sdk/idempotency_key'
require 'pagbank_sdk/card'
require 'pagbank_sdk/status'
require 'pagbank_sdk/search_result'
require 'pagbank_sdk/subscription_result'
require 'pagbank_sdk/plan_result'
require 'pagbank_sdk/records/plan'
require 'pagbank_sdk/records/customer'
require 'pagbank_sdk/records/subscription'
require 'pagbank_sdk/records/invoice'
require 'pagbank_sdk/records/payment'
require 'pagbank_sdk/records/refund'
require 'pagbank_sdk/webhook'

# Unofficial Ruby SDK for the PagBank recurring payments API.
# See docs/ESPECIFICACAO.md for the public interface.
module PagBankSDK
end
