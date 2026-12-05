# frozen_string_literal: true

require 'simplecov'

# Coverage thresholds apply once there is real code beyond the version constant.
skeleton = %w[lib/pagbank_sdk.rb lib/pagbank_sdk/version.rb].map do |path|
  File.expand_path("../#{path}", __dir__)
end
real_code = (Dir[File.expand_path('../lib/**/*.rb', __dir__)] - skeleton).any?

SimpleCov.start do
  enable_coverage :branch
  skip '/spec/'
  minimum_coverage line: 95, branch: 85 if real_code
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
