# frozen_string_literal: true

require 'simplecov'

SimpleCov.start do
  enable_coverage :branch
  skip '/spec/'
  minimum_coverage line: 95, branch: 85
end

require 'webmock/rspec'
require 'pagbank_sdk'

Dir[File.expand_path('support/**/*.rb', __dir__)].each { |file| require file }

WebMock.disable_net_connect!

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end
end
