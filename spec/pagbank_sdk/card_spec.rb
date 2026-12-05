# frozen_string_literal: true

RSpec.describe PagBankSDK::Card do
  {
    '123' => '123', '7' => '007', '07' => '007', 42 => '042', ' 0 1 2 ' => '012',
    '000' => '000', '0123' => '0123', '1234' => '1234', 'a1b2' => '012'
  }.each do |raw, code|
    it "turns #{raw.inspect} into #{code.inspect}" do
      expect(described_class.security_code(raw)).to eq(code)
    end
  end

  [nil, '', '   ', 'abc', '١٢٣'].each do |raw|
    it "raises InvalidInput for #{raw.inspect}" do
      expect { described_class.security_code(raw) }
        .to raise_error(PagBankSDK::InvalidInput, 'security_code has no digits')
    end
  end
end
