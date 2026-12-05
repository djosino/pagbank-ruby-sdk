# frozen_string_literal: true

# Synthetic-data rule from the repo-structure spec: fixtures may only carry the
# fictional CPFs listed in spec/support/synthetic_data.rb.
module DataRules
  FORMATTED_CPF = /(?<!\d)\d{3}\.\d{3}\.\d{3}-\d{2}(?!\d)/
  BARE_ELEVEN = /(?<!\d)\d{11}(?!\d)/

  module_function

  def violations(path)
    text = File.read(path)
    found = text.scan(FORMATTED_CPF).map { |cpf| cpf.delete('.-') } +
            text.scan(BARE_ELEVEN).select { |digits| cpf?(digits) }

    (found.uniq - SyntheticData::CPFS).map do |cpf|
      "#{File.basename(path)}: CPF outside the synthetic list #{cpf}"
    end
  end

  def cpf?(digits)
    return true if digits.chars.uniq.one? # repeated digits, as in documentation samples

    numbers = digits.chars.map(&:to_i)
    [9, 10].all? { |size| numbers[size] == check_digit(numbers.first(size)) }
  end

  def check_digit(numbers)
    sum = numbers.each_with_index.sum do |number, index|
      number * (numbers.size + 1 - index)
    end
    remainder = (sum * 10) % 11
    remainder == 10 ? 0 : remainder
  end
end

RSpec.describe 'Synthetic data conventions' do
  fixtures = Dir[
    RepoRoot.join('{spec,docs,lib}/**/*'), RepoRoot.join('*.md')
  ].reject { |path| path.end_with?('_spec.rb') && path.include?('data_spec') }
   .select { |path| File.file?(path) }
  fixtures.reject! { |path| path.include?('/spec/fixtures/data_invalid/') }

  fixtures.each do |path|
    it "#{path.delete_prefix("#{RepoRoot::PATH}/")} carries only synthetic CPFs" do
      expect(DataRules.violations(path)).to be_empty
    end
  end

  it 'flags formatted and bare CPFs outside the list but keeps synthetic ones' do
    path = RepoRoot.fixture('data_invalid/real_looking_cpf.json')
    violations = DataRules.violations(path)

    expect(violations).to eq(
      ['real_looking_cpf.json: CPF outside the synthetic list 52998224725'],
    )
  end
end
