# frozen_string_literal: true

# Rule "Meça a API real pelo runbook de homologação" (docs/rules/ai-usage.md).
RSpec.describe 'Homologation scripts' do
  # rubocop:disable-next RSpec/LeakyLocalVariable -- read at load time to define examples
  scripts = Dir[RepoRoot.join('script/homologacao/*.rb')]

  let(:runbook) { File.read(RepoRoot.join('docs/HOMOLOGACAO.md')) }

  it 'exist' do
    expect(scripts).not_to be_empty
  end

  scripts.each do |path|
    describe File.basename(path) do
      let(:source) { File.read(path) }

      it 'is cited in docs/HOMOLOGACAO.md' do
        expect(runbook).to include(path.delete_prefix("#{RepoRoot::PATH}/"))
      end

      # Not a default gem on the maintainer's Ruby: use unpack1('m0') / pack('m0').
      it 'does not require base64' do
        expect(source).not_to match(/require[ (]\s*['"]base64['"]/)
      end

      it 'never prints an environment value' do
        expect(source).not_to match(/\b(puts|print|p|pp|warn)\b[^\n]*ENV/)
      end
    end
  end
end
