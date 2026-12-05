# frozen_string_literal: true

# Only these personal identifiers may appear in spec/fixtures. They are fictional:
# valid check digits, never tied to a real person. The conventions data spec
# rejects any other CPF found in a fixture.
module SyntheticData
  CPFS = %w[
    12345678909
    11144477735
    23456789173
    99999999999
  ].freeze
end
