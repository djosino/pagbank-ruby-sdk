# frozen_string_literal: true

require 'yaml'

# Release spec: nothing publishes unless someone starts the workflow by hand.
RSpec.describe 'Release workflow' do
  let(:workflow) { YAML.safe_load_file(RepoRoot.join('.github/workflows/release.yml')) }

  it 'is started only by hand' do
    # YAML 1.1 reads the "on" key as true.
    expect(workflow[true].keys).to eq(['workflow_dispatch'])
  end

  it 'publishes only after CI' do
    expect(workflow.dig('jobs', 'tag', 'needs')).to include('ci')
  end
end
