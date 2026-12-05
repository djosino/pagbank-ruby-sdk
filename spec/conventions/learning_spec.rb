# frozen_string_literal: true

require 'json'
require 'ripper'

# What can be enforced of the learning loop (docs/rules/learning.md, code-comments.md,
# docs-sync.md).
module LearningRules
  HISTORY = /code[- ]review|correct-course|\bstory[ -]?\d/i

  module_function

  def history_comments(path)
    Ripper.lex(File.read(path))
          .select { |(_, type, value)| type == :on_comment && value.match?(HISTORY) }
          .map { |((line, _), _, _)| "#{File.basename(path)}:#{line}" }
  end

  def cited_specs(path)
    File.read(path).scan(%r{`(spec/[^`\s*<>{}]+\.rb)`}).flatten.uniq
  end
end

RSpec.describe 'Learning loop conventions' do
  let(:agents) { File.read(RepoRoot.join('AGENTS.md')) }

  # rubocop:disable RSpec/LeakyLocalVariable -- read at load time to define examples
  Dir[RepoRoot.join('docs/rules/*.md')].each do |path|
    name = File.basename(path)

    it "lists #{name} in the AGENTS.md index" do
      expect(agents).to include("| [`docs/rules/#{name}`](docs/rules/#{name}) |")
    end

    it "#{name} cites only specs that exist" do
      missing = LearningRules.cited_specs(path)
                             .reject { |spec| File.exist?(RepoRoot.join(spec)) }

      expect(missing).to be_empty
    end
  end

  Dir[RepoRoot.join('{lib,bin}/**/*')].select { |path| File.file?(path) }.each do |path|
    it "#{path.delete_prefix("#{RepoRoot::PATH}/")} has no history in comments" do
      expect(LearningRules.history_comments(path)).to be_empty
    end
  end

  Dir[RepoRoot.join('lib/**/*.rb')].each do |path|
    relative = path.delete_prefix("#{RepoRoot::PATH}/")

    it "maps #{relative} in AGENTS.md" do
      expect(agents).to include("`#{relative}`")
    end
  end

  # rubocop:enable RSpec/LeakyLocalVariable

  it 'flags history in a trailing comment' do
    path = RepoRoot.fixture('learning_invalid/history.rb')

    expect(LearningRules.history_comments(path)).to eq(['history.rb:3'])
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
