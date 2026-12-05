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
end
