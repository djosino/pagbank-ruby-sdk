# frozen_string_literal: true

# docs/rules/api-fidelity.md: every error class, and every status the parser maps to one,
# is in the error tables of docs/ESPECIFICACAO.md §8 and of the README. A status the
# PagBank answers but STATUS_ERRORS leaves out falls into the base Error without anyone
# noticing (the 422 of issue #66).
RSpec.describe 'error conventions' do
  # `| `ClassName` (`reader`) | when |` => { 'ClassName' => [statuses in "when"] }
  def self.error_rows(file, heading)
    section = File.read(RepoRoot.join(file)).split(/^## /).find do |part|
      part.start_with?(heading)
    end
    section.scan(/^\| `(\w+)`[^|]*\| ([^|\n]*)\|/).to_h do |name, text|
      [name, text.scan(/\b\d{3}\b/).map(&:to_i)]
    end
  end

  def short(klass) = klass.name.split('::').last

  let(:mapped) { PagBankSDK::ResponseParser::STATUS_ERRORS.transform_values { short(_1) } }
  let(:classes) do
    constants = PagBankSDK.constants.map { |name| PagBankSDK.const_get(name) }
    constants.select { |constant| constant.is_a?(Class) && constant < PagBankSDK::Error }
             .map { |klass| short(klass) }
  end

  { 'docs/ESPECIFICACAO.md' => '8. Respostas e erros', 'README.md' => 'Erros' }
    .each do |file, heading|
      describe "#{file}, ## #{heading}" do
        let(:rows) { self.class.error_rows(file, heading) }

        it 'lists every error class' do
          expect(classes - rows.keys).to eq([])
        end

        it 'lists every mapped status in the row of its class' do
          missing = mapped.filter_map do |status, name|
            status unless rows.fetch(name, []).include?(status)
          end

          expect(missing).to eq([])
        end

        it 'lists no status the parser does not map to that class' do
          listed = rows.flat_map { |name, statuses| statuses.map { [_1, name] } }

          expect(listed.reject { |status, name| mapped[status] == name }).to eq([])
        end
      end
    end
end
