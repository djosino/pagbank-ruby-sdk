# frozen_string_literal: true

require 'yaml'

# Workflow rules from the repo-quality-gates spec, enforced as code. Each rule
# returns violation messages so the same checks run on real workflows and on the
# deliberately broken ones in spec/fixtures/workflows_invalid.
module WorkflowRules
  MIN_RUBY = Gem::Version.new('3.3')
  PINNED_USES = /\Auses:\s+\S+@[0-9a-f]{40}\s+#\s*\S+/
  LOCAL_USES = %r{\Auses:\s+\./}

  module_function

  def violations(path)
    workflow = YAML.safe_load_file(path) || {}

    [
      *permission_violations(workflow),
      *concurrency_violations(workflow),
      *timeout_violations(workflow),
      *matrix_violations(workflow),
      *action_violations(path),
    ]
  end

  def permission_violations(workflow)
    return ['missing top-level permissions'] unless workflow['permissions']
    return [] if workflow['permissions'] == { 'contents' => 'read' }

    ['top-level permissions must be exactly contents: read']
  end

  def concurrency_violations(workflow)
    concurrency = workflow['concurrency']
    return ['missing concurrency'] unless concurrency.is_a?(Hash) && concurrency['group']
    return [] if concurrency.key?('cancel-in-progress')

    ['concurrency must set cancel-in-progress']
  end

  def timeout_violations(workflow)
    workflow.fetch('jobs', {}).filter_map do |name, job|
      next if job.key?('uses') # reusable workflow calls cannot set a timeout

      "job #{name} missing timeout-minutes" unless job.key?('timeout-minutes')
    end
  end

  def matrix_violations(workflow)
    workflow.fetch('jobs', {}).flat_map do |name, job|
      rubies = Array(job.dig('strategy', 'matrix', 'ruby'))
      rubies.filter_map do |version|
        next unless version.to_s.match?(/\A\d+(\.\d+)*\z/)
        next if Gem::Version.new(version.to_s) >= MIN_RUBY

        "job #{name} matrix includes unsupported Ruby #{version}"
      end
    end
  end

  def action_violations(path)
    File.readlines(path, chomp: true).filter_map do |line|
      stripped = line.strip.delete_prefix('- ')
      next unless stripped.start_with?('uses:')
      next if stripped.match?(LOCAL_USES) || stripped.match?(PINNED_USES)

      "action not pinned by SHA with version comment: #{stripped}"
    end
  end
end

RSpec.describe 'Workflow conventions' do
  describe 'real workflows' do
    Dir[RepoRoot.join('.github/workflows/*.{yml,yaml}')].each do |path|
      it "#{File.basename(path)} follows every workflow rule" do
        expect(WorkflowRules.violations(path)).to be_empty
      end
    end
  end

  describe 'invalid fixtures' do
    {
      'unpinned_action.yml' => /not pinned by SHA/,
      'no_permissions.yml' => /missing top-level permissions/,
      'no_timeout.yml' => /missing timeout-minutes/,
      'no_concurrency.yml' => /missing concurrency/,
      'eol_ruby.yml' => /unsupported Ruby 3\.0/,
    }.each do |fixture, expected|
      it "flags #{fixture}" do
        path = RepoRoot.fixture('workflows_invalid', fixture)

        expect(WorkflowRules.violations(path)).to include(expected)
      end
    end
  end
end
