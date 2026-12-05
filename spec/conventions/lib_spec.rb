# frozen_string_literal: true

require 'ripper'

# Debug-output rule: lib/ never prints.
# Ripper keeps comments and strings out of the match.
module LibRules
  PRINTERS = %w[puts p pp print warn].freeze
  STREAMS = %w[$stdout $stderr STDOUT STDERR Kernel].freeze

  module_function

  def violations(path)
    tokens = Ripper.lex(File.read(path)).reject { |(_, type, _)| type == :on_sp }

    tokens.each_with_index.filter_map do |((line, _), type, value), index|
      next unless type == :on_ident && PRINTERS.include?(value)
      next unless printing?(tokens, index)

      "#{File.basename(path)}:#{line}: debug output `#{value}`"
    end
  end

  # A bare call prints; `logger.warn` does not, `$stdout.puts` does.
  def printing?(tokens, index)
    return true if index.zero?

    _, type, value = tokens[index - 1]
    return STREAMS.include?(tokens[index - 2][2]) if ['.', '&.', '::'].include?(value)

    type != :on_symbeg && value != 'def'
  end
end

RSpec.describe 'lib conventions' do
  Dir[RepoRoot.join('lib/**/*.rb')].each do |path|
    it "#{path.delete_prefix("#{RepoRoot::PATH}/")} has no debug output" do
      expect(LibRules.violations(path)).to be_empty
    end
  end

  it 'flags puts and pp calls but ignores comments and strings' do
    violations = LibRules.violations(RepoRoot.fixture('lib_invalid/debug.rb'))

    expect(violations).to eq(
      ['debug.rb:8: debug output `puts`', 'debug.rb:9: debug output `pp`'],
    )
  end
end
