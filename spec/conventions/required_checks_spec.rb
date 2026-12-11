# frozen_string_literal: true

require 'yaml'

# Check names that a workflow publishes on a pull request, as GitHub shows them:
# the job `name` (or its id) with `${{ matrix.<axis> }}` expanded for each matrix value.
module CheckNames
  MATRIX_REF = /\$\{\{\s*matrix\.(\w+)\s*\}\}/

  module_function

  def from_workflow(path)
    workflow = YAML.safe_load_file(path) || {}
    workflow.fetch('jobs', {}).flat_map { |id, job| from_job(id, job) }
  end

  def from_job(id, job)
    template = job.fetch('name', id)
    matrix = job.dig('strategy', 'matrix') || {}
    if matrix.key?('include') || matrix.key?('exclude')
      raise ArgumentError, "job #{id}: matrix include/exclude is not expanded here"
    end

    axes = template.scan(MATRIX_REF).flatten.uniq
    combinations(axes.to_h { |axis| [axis, Array(matrix.fetch(axis))] }).map do |values|
      template.gsub(MATRIX_REF) { values.fetch(Regexp.last_match(1)).to_s }
    end
  end

  def combinations(axes)
    axes.reduce([{}]) do |acc, (axis, values)|
      acc.product(values).map { |partial, value| partial.merge(axis => value) }
    end
  end
end

RSpec.describe 'Required status checks' do
  let(:mirror) { YAML.safe_load_file(RepoRoot.join('.github/required-checks.yml')) }

  let(:workflow) { YAML.safe_load_file(RepoRoot.join('.github/workflows/ci.yml')) }

  it 'only requires checks that ci.yml publishes' do
    published = CheckNames.from_workflow(RepoRoot.join('.github/workflows/ci.yml'))

    expect(published).to include(*mirror.fetch('checks'))
  end

  it 'requires the CI gate, which waits for every other job' do
    jobs = workflow.fetch('jobs')

    expect(mirror.fetch('checks')).to eq(['CI'])
    expect(jobs.fetch('ci').fetch('needs')).to match_array(jobs.keys - ['ci'])
  end

  it 'keeps the ruleset strict and pinned to GitHub Actions' do
    expect(mirror).to include('strict' => true, 'integration_id' => 15_368)
  end

  describe CheckNames do
    it 'expands the matrix into one check per value' do
      job = {
        'name' => 'Test (Ruby ${{ matrix.ruby }})',
        'strategy' => { 'matrix' => { 'ruby' => ['3.3', 'ruby'] } },
      }

      expect(described_class.from_job('test', job))
        .to eq(['Test (Ruby 3.3)', 'Test (Ruby ruby)'])
    end

    it 'falls back to the job id without a name' do
      expect(described_class.from_job('lint', {})).to eq(['lint'])
    end

    it 'refuses matrix include/exclude instead of guessing the names' do
      job = { 'strategy' => { 'matrix' => { 'include' => [{ 'ruby' => '3.3' }] } } }

      expect { described_class.from_job('test', job) }
        .to raise_error(ArgumentError, /include/)
    end
  end
end
