# frozen_string_literal: true

require_relative 'lib/pagbank_sdk/version'

Gem::Specification.new do |spec|
  spec.name    = 'pagbank-ruby-sdk'
  spec.version = PagBankSDK::VERSION
  spec.authors = ['Danilo Josino']

  spec.summary     = 'Ruby SDK for the PagBank recurring payments API'
  spec.description = 'Unofficial Ruby SDK for the PagBank recurring payments ' \
                     'and Connect APIs. No runtime dependencies beyond the Ruby stdlib.'
  spec.homepage = 'https://github.com/djosino/pagbank-ruby-sdk'
  spec.license  = 'MIT'

  spec.required_ruby_version = '>= 3.3'

  spec.files = Dir['lib/**/*.rb'] + %w[README.md REVISION LICENSE]
  spec.require_paths = ['lib']

  spec.metadata['source_code_uri']       = spec.homepage
  spec.metadata['changelog_uri']         = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['bug_tracker_uri']       = "#{spec.homepage}/issues"
  spec.metadata['rubygems_mfa_required'] = 'true'
end
