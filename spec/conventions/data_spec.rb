# frozen_string_literal: true

# Synthetic-data rule: fixtures may only carry the
# fictional CPFs listed in spec/support/synthetic_data.rb.
module DataRules
  FORMATTED_CPF = /(?<!\d)\d{3}[. ]\d{3}[. ]\d{3}[- ]\d{2}(?!\d)/
  BARE_ELEVEN = /(?<!\d)\d{11}(?!\d)/
  # PagBank ids (SUBS_, CUST_, PLAN_, CARD_...). A real one copied from a sandbox
  # capture (issue #58) has many distinct hex digits; a synthetic one at most two.
  PAGBANK_ID = /\b[A-Z]{4}_(\h{8}-\h{4}-\h{4}-\h{4}-\h{12})\b/

  module_function

  def violations(path)
    text = File.read(path, encoding: 'UTF-8').scrub
    found = text.scan(FORMATTED_CPF).map { |cpf| cpf.delete('. -') } +
            text.scan(BARE_ELEVEN).select { |digits| cpf?(digits) }

    (found.uniq - SyntheticData::CPFS).map do |cpf|
      "#{File.basename(path)}: CPF outside the synthetic list #{cpf}"
    end + id_violations(path, text)
  end

  def id_violations(path, text)
    ids = text.to_enum(:scan, PAGBANK_ID).map { Regexp.last_match }
              .reject { |match| match[1].delete('-').chars.uniq.size <= 2 }
    ids.map { |match| match[0] }.uniq.map do |id|
      "#{File.basename(path)}: PagBank id that is not synthetic #{id}"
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
  listed = IO.popen(
    ['git', '-C', RepoRoot::PATH, 'ls-files', '-co', '--exclude-standard'], &:read
  ).split("\n")
  fixtures = listed.reject { |name| name.end_with?('conventions/data_spec.rb') }
                   .map { |name| RepoRoot.join(name) }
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

  it 'flags a PagBank id copied from a capture but keeps synthetic ones' do
    path = RepoRoot.fixture('data_invalid/real_looking_id.json')
    violations = DataRules.violations(path)

    expect(violations).to eq(
      ['real_looking_id.json: PagBank id that is not synthetic ' \
       'CUST_3F2A9C1E-7B4D-4E8A-9C21-5D6E7F8A9B0C'],
    )
  end
end
