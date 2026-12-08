# frozen_string_literal: true

require 'json'

# Agent configuration rules.
RSpec.describe 'AI assistance configuration' do
  let(:settings) { JSON.parse(File.read(RepoRoot.join('.claude/settings.json'))) }
  let(:permissions) { settings.fetch('permissions') }
  let(:gitignore) { File.read(RepoRoot.join('.gitignore')).lines.map(&:strip) }

  it 'denies the dangerous commands and secret files' do
    required = [
      'Bash(git push origin main:*)', 'Bash(git push --force:*)',
      'Bash(git reset --hard:*)', 'Bash(rm -rf:*)', 'Bash(*--no-verify*)',
      'Bash(wget:*)', 'Read(./.env)', 'Read(./.env.*)',
      'Read(./**/*.pem)', 'Read(./**/*.key)', 'Read(./**/credentials*)',
      'Bash(git push origin HEAD:main:*)', 'Bash(git commit -n:*)',
      'Bash(git config *core.hooksPath *)', 'Bash(*gem push*)',
      'Edit(./.githooks/**)', 'Write(./.githooks/**)',
      'Edit(./.claude/settings.json)', 'Write(./.claude/settings.json)'
    ]

    expect(permissions.fetch('deny')).to include(*required)
  end

  it 'allows curl only to the PagBank documentation host' do
    curl_rules = permissions.fetch('allow').grep(/curl/)

    expect(curl_rules).to all(include('developer.pagbank.com.br'))
    expect(permissions.fetch('allow')).not_to include('Bash(curl:*)', 'Bash(curl *)')
  end

  it 'does not allow running arbitrary commands through bundle or just' do
    expect(permissions.fetch('allow')).not_to include('Bash(bundle:*)', 'Bash(just:*)')
  end

  it 'ignores key and credential files' do
    expect(gitignore).to include('*.pem', '*.key', 'credentials*')
  end

  it 'does not allow broad git or home directory access' do
    allowed = permissions.fetch('allow')

    expect(allowed).not_to include('Bash(git:*)')
    expect(allowed.grep(/~/)).to be_empty
  end

  it 'has no hooks that log every tool call' do
    expect(settings).not_to have_key('hooks')
  end

  it 'ignores personal settings and env files but versions the skills' do
    expect(gitignore).to include('.claude/settings.local.json', '.env', '.env.*')
    expect(gitignore.grep(%r{\A\.claude/skills})).to be_empty
  end

  %w[gen-endpoint sync-spec release].each do |skill|
    it "versions the #{skill} skill" do
      path = RepoRoot.join('.claude/skills', skill, 'SKILL.md')

      expect(File.read(path)).to start_with("---\nname: #{skill}\n")
    end
  end

  it 'keeps CLAUDE.md as an import of AGENTS.md' do
    claude = File.read(RepoRoot.join('CLAUDE.md'))

    expect(claude.lines.first.strip).to eq('@AGENTS.md')
  end
end
