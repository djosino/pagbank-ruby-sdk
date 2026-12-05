# frozen_string_literal: true

require 'json'

# What can be enforced of the learning loop (docs/rules/learning.md, code-comments.md).
RSpec.describe 'Learning loop conventions' do
  # rubocop:disable-next RSpec/LeakyLocalVariable -- read at load time to define examples
  history = /^\s*#.*(code-review|correct-course|\bStory \d)/i
  let(:agents) { File.read(RepoRoot.join('AGENTS.md')) }

  # rubocop:disable RSpec/LeakyLocalVariable -- read at load time to define examples
  Dir[RepoRoot.join('docs/rules/*.md')].each do |path|
    name = File.basename(path)

    it "lists #{name} in the AGENTS.md index" do
      expect(agents).to include("| [`docs/rules/#{name}`](docs/rules/#{name}) |")
    end
  end

  # rubocop:enable RSpec/LeakyLocalVariable

  Dir[RepoRoot.join('lib/**/*.rb')].each do |path|
    it "#{path.delete_prefix("#{RepoRoot::PATH}/")} has no history in comments" do
      expect(File.readlines(path).grep(history)).to be_empty
    end
  end

  it 'keeps the end of implementation checklist' do
    expect(agents).to include('## Ao final de cada implementação (obrigatório)')
  end

  it 'asks for the lesson in the pull request template' do
    template = File.read(RepoRoot.join('.github/pull_request_template.md'))

    expect(template).to include('sem rule nova', 'docs/rules/docs-sync.md',
      'docs/DEBITOS.md')
  end

  it 'denies the agent turning the hooks off' do
    settings = JSON.parse(File.read(RepoRoot.join('.claude/settings.json')))

    expect(settings.dig('permissions', 'deny'))
      .to include('Bash(git -c *hooksPath*)')
  end
end
