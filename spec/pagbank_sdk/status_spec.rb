# frozen_string_literal: true

RSpec.describe PagBankSDK::Status do
  it 'lists the subscription status Strings' do
    expect(described_class::Subscription::ALL).to eq(
      %w[ACTIVE EXPIRED CANCELED SUSPENDED OVERDUE TRIAL PENDING PENDING_ACTION],
    )
    expect(described_class::Subscription::PENDING_ACTION).to eq('PENDING_ACTION')
  end

  # https://developer.pagbank.com.br/reference/listar-faturas-de-assinatura
  it 'lists the invoice status Strings' do
    expect(described_class::Invoice::ALL).to eq(%w[PAID UNPAID WAITING OVERDUE])
    expect(described_class::Invoice::PAID).to eq('PAID')
  end
end
