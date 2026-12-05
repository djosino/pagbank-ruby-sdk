# frozen_string_literal: true

# Runtime rule: lib/ requires only default gems, so the gem installs and loads outside
# Bundler. bigdecimal, logger and base64 are bundled gems on current Ruby versions.
RSpec.describe 'lib requires' do
  # rubocop:disable-next RSpec/LeakyLocalVariable -- read at load time to define examples
  default_gems = %w[
    date digest digest/sha1 json net/http openssl securerandom time timeout uri
  ]

  Dir[RepoRoot.join('lib/**/*.rb')].each do |path|
    it "#{path.delete_prefix("#{RepoRoot::PATH}/")} requires only default gems" do
      requires = File.read(path).scan(/^\s*require[ (]\s*['"]([^'"]+)['"]/).flatten

      external = requires.grep_v(%r{\Apagbank_sdk(/|\z)})
      expect(external - default_gems).to be_empty
    end
  end

  it 'declares no runtime dependency' do
    gemspec = File.read(RepoRoot.join('pagbank-ruby-sdk.gemspec'))

    expect(gemspec).not_to match(/add_(runtime_)?dependency/)
  end

  # Loads the library with no gems at all: only the Ruby stdlib is reachable.
  it 'loads with the stdlib alone' do
    script = 'require "pagbank_sdk"; print PagBankSDK::VERSION'
    output = IO.popen(
      [RbConfig.ruby, '--disable-gems', "-I#{RepoRoot.join('lib')}", '-e', script],
      err: %i[child out], &:read
    )

    expect(output).to eq(File.read(RepoRoot.join('REVISION')).strip)
  end
end
