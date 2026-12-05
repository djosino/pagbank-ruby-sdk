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

  it 'publishes to RubyGems only when the owner turned it on' do
    expect(workflow.dig('jobs', 'rubygems', 'if'))
      .to eq("${{ vars.PUBLISH_TO_RUBYGEMS == 'true' }}")
  end

  it 'refuses to release while a pending item blocks it' do
    commands = workflow.dig('jobs', 'prepare', 'steps').filter_map { |step| step['run'] }

    expect(commands.join).to include('bloqueia a 0.1.0', 'docs/PENDENCIAS-PAGBANK.md')
  end

  it 'keeps the dependency audit and the secret scan in CI' do
    ci = File.read(RepoRoot.join('.github/workflows/ci.yml'))

    expect(ci).to include('bundler-audit check', 'gitleaks/gitleaks-action@')
  end
end
