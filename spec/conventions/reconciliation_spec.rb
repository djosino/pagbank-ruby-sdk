# frozen_string_literal: true

# docs/rules/money-safety.md: every create_or_find reconciles the same way, and every
# ambiguity it raises can be rescued as one class.
RSpec.describe 'create_or_find conventions' do
  def self.reconciling_resources
    Dir[RepoRoot.join('lib/pagbank_sdk/resources/*.rb')]
      .select { |path| File.read(path).include?('def create_or_find') }
  end

  it 'finds the resources that reconcile' do
    expect(self.class.reconciling_resources.map { |path| File.basename(path) })
      .to contain_exactly('plans.rb', 'subscriptions.rb')
  end

  reconciling_resources.each do |path|
    describe File.basename(path) do
      let(:source) { File.read(path) }

      # The shared helpers refuse a missing reference_id before any request and compare
      # it exactly: the PagBank filter matches by substring (P-22).
      it 'takes the reference_id and the exact match from Resources::Base' do
        expect(source).to include('reconciliation_reference(', 'exact_matches(')
      end

      # The complete listing or an error (§7), never a search page.
      it 'lists through Resources::Base#paginate' do
        expect(source).to include('paginate(')
      end
    end
  end

  it 'makes every Ambiguous error an AmbiguousMatch' do
    ambiguous = PagBankSDK.constants.grep(/\AAmbiguous/)
                          .map { |name| PagBankSDK.const_get(name) }

    expect(ambiguous)
      .to include(PagBankSDK::AmbiguousSubscription, PagBankSDK::AmbiguousPlan)
    expect(ambiguous - [PagBankSDK::AmbiguousMatch]).to all(be < PagBankSDK::AmbiguousMatch)
  end
end
