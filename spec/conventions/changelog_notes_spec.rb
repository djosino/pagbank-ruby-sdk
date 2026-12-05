# frozen_string_literal: true

require 'open3'
require 'tmpdir'

# bin/changelog-notes feeds the release notes and fails the release when the
# version in REVISION has no changelog section.
RSpec.describe 'bin/changelog-notes' do
  let(:script) { RepoRoot.join('bin/changelog-notes') }
  let(:changelog) do
    <<~MD
      # Changelog

      ## [Unreleased]

      ### Added
      - Pending item.

      ## [0.2.0] — 2026-11-01

      ### Added
      - Endpoint X.

      ### Fixed
      - Bug Y.

      ## [0.1.0] — 2026-10-01

      ### Added
      - First release.
    MD
  end

  def run_script(version, content)
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'CHANGELOG.md')
      File.write(path, content)
      Open3.capture3(RbConfig.ruby, script, version, path)
    end
  end

  it 'prints only the requested version section' do
    stdout, _stderr, status = run_script('0.2.0', changelog)

    expect(status).to be_success
    expect(stdout).to eq("### Added\n- Endpoint X.\n\n### Fixed\n- Bug Y.\n")
  end

  it 'fails when the version has no section' do
    _stdout, stderr, status = run_script('0.3.0', changelog)

    expect(status).not_to be_success
    expect(stderr).to eq("CHANGELOG has no section for 0.3.0\n")
  end

  it 'fails when the section is empty' do
    content = "## [0.1.0] — 2026-10-01\n\n## [0.0.1]\n"
    _stdout, stderr, status = run_script('0.1.0', content)

    expect(status).not_to be_success
    expect(stderr).to eq("CHANGELOG section for 0.1.0 is empty\n")
  end
end
