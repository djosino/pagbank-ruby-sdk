# frozen_string_literal: true

require 'open3'
require 'tmpdir'

# The Git hooks are the local barrier behind "PR only, Conventional Commits".
RSpec.describe 'Git hooks' do
  describe '.githooks/commit-msg' do
    def run_hook(message)
      Dir.mktmpdir do |dir|
        file = File.join(dir, 'COMMIT_EDITMSG')
        File.write(file, "#{message}\n\nbody line\n")
        Open3.capture3(RepoRoot.join('.githooks/commit-msg'), file)
      end
    end

    [
      'feat(gem): adiciona o esqueleto',
      'fix(client)!: corrige o tratamento de erro',
      'chore: atualiza dependências',
      'chore(deps): bump rubocop from 1.0 to 1.1',
      'Merge pull request #1 from djosino/feat/x',
    ].each do |message|
      it "accepts #{message.inspect}" do
        _stdout, _stderr, status = run_hook(message)

        expect(status).to be_success
      end
    end

    [
      'ajustes',
      'feat: Descrição com maiúscula',
      'feature(gem): tipo desconhecido',
      'feat(Gem): escopo com maiúscula',
      'feat(gem) sem dois pontos',
      '',
    ].each do |message|
      it "rejects #{message.inspect}" do
        _stdout, stderr, status = run_hook(message)

        expect(status).not_to be_success
        expect(stderr).to include('not a Conventional Commit')
      end
    end
  end

  describe '.githooks/pre-push' do
    def run_hook(remote_ref)
      line = "refs/heads/work abc123 #{remote_ref} def456\n"
      Open3.capture3(RepoRoot.join('.githooks/pre-push'), stdin_data: line)
    end

    it 'blocks a push to main' do
      _stdout, stderr, status = run_hook('refs/heads/main')

      expect(status).not_to be_success
      expect(stderr).to include('push to main is blocked')
    end

    it 'allows a push to a feature branch' do
      _stdout, _stderr, status = run_hook('refs/heads/feat/hooks')

      expect(status).to be_success
    end

    it 'allows a branch whose name only contains main' do
      _stdout, _stderr, status = run_hook('refs/heads/maintenance')

      expect(status).to be_success
    end
  end

  describe 'bin/setup' do
    it 'points core.hooksPath to .githooks' do
      setup = File.read(RepoRoot.join('bin/setup'))

      expect(setup).to include('git config core.hooksPath .githooks')
    end
  end
end
