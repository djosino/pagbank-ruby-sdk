# frozen_string_literal: true

# The sandbox rejects the documented x-idempotency-key (docs/rules/api-fidelity.md).
RSpec.describe 'PagBank protocol conventions' do
  it 'never sends x-idempotency-key from lib' do
    offenders = Dir[RepoRoot.join('lib/**/*.rb')].select do |path|
      File.readlines(path).reject { |line| line.lstrip.start_with?('#') }
          .any? { |line| line.downcase.include?('x-idempotency-key') }
    end

    expect(offenders).to be_empty
  end

  # One transport only, so retries stay off and nothing escapes the filter
  # (docs/rules/security.md).
  it 'opens connections only in lib/pagbank_sdk/http.rb' do
    users = Dir[RepoRoot.join('lib/**/*.rb')].select do |path|
      File.read(path).match?(/Net::HTTP\b/)
    end

    expect(users).to eq([RepoRoot.join('lib/pagbank_sdk/http.rb')])
  end

  # A fixed host needs an official page and a recorded maintainer decision
  # (docs/rules/api-fidelity.md, P-1 and P-11).
  it 'records every fixed environment host in docs/PENDENCIAS-PAGBANK.md' do
    pending_doc = File.read(RepoRoot.join('docs/PENDENCIAS-PAGBANK.md'))
    hosts = [PagBankSDK::Configuration::SUBSCRIPTION_HOSTS, PagBankSDK::Connect::HOSTS]
            .flat_map(&:values).map { |url| URI(url).host }

    expect(hosts.reject { |host| pending_doc.include?("`#{host}`") }).to be_empty
  end
end
