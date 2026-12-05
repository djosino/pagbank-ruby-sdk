default: test

test:
    bundle exec rspec

format:
    bundle exec rubocop -A

format-check:
    bundle exec rubocop

audit:
    bundle exec bundler-audit check --update

build:
    gem build pagbank-ruby-sdk.gemspec
    rm -f pagbank-ruby-sdk-*.gem

ci: format-check test audit build
