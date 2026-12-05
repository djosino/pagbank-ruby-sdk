# frozen_string_literal: true

require 'open3'
require 'tmpdir'

# bin/prepare-release is what the manual release workflow commits to main.
RSpec.describe 'bin/prepare-release' do
  let(:script) { RepoRoot.join('bin/prepare-release') }
  let(:changelog) do
    <<~MD
      # Changelog

      ## [Unreleased]

      ### Added
      - Pending item.

      ## [0.2.0] — 2026-12-04

      ### Added
      - Endpoint X.
    MD
  end

  def prepare(bump, revision: '0.2.3', content: changelog)
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'REVISION'), "#{revision}\n")
      File.write(File.join(dir, 'CHANGELOG.md'), content)
      stdout, stderr, status = Open3.capture3(RbConfig.ruby, script, bump,
        '2026-12-10', dir)
      files = %w[REVISION CHANGELOG.md].map do |name|
        File.read(File.join(dir, name), encoding: 'UTF-8')
      end
      [stdout, stderr, status, *files]
    end
  end

  { 'patch' => '0.2.4', 'minor' => '0.3.0', 'major' => '1.0.0' }.each do |bump, version|
    it "bumps #{bump} to #{version}" do
      stdout, _stderr, status, revision, = prepare(bump)

      expect([status.success?, stdout, revision])
        .to eq([true, "#{version}\n", "#{version}\n"])
    end
  end

  it 'moves the unreleased notes under the new version and leaves it empty' do
    *, result = prepare('patch')

    expect(result).to include(
      "## [Unreleased]\n\n## [0.2.4] — 2026-12-10\n\n### Added\n- Pending item.\n",
    )
  end

  it 'refuses an empty Unreleased section and writes nothing', :aggregate_failures do
    content = "## [Unreleased]\n\n## [0.2.3] — 2026-12-04\n\n- Item.\n"
    _stdout, stderr, status, revision, result = prepare('patch', content:)

    expect(status).not_to be_success
    expect(stderr).to eq("nothing to release: [Unreleased] is empty\n")
    expect([revision, result]).to eq(["0.2.3\n", content])
  end

  it 'refuses a first release that is not minor' do
    _stdout, stderr, status, = prepare('patch', revision: '0.0.0')

    expect([status.success?, stderr]).to match([false, /must be minor/])
  end

  it 'refuses a section with only a heading' do
    content = "## [Unreleased]\n\n### Added\n"
    _stdout, _stderr, status, = prepare('patch', content:)

    expect(status).not_to be_success
  end

  it 'refuses an unknown bump' do
    _stdout, stderr, status, = prepare('huge')

    expect([status.success?, stderr]).to match([false, /usage/])
  end

  it 'refuses a REVISION that is not X.Y.Z' do
    _stdout, stderr, status, = prepare('patch', revision: 'v1')

    expect([status.success?, stderr]).to match([false, /not X\.Y\.Z/])
  end
end
