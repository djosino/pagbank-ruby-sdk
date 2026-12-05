# frozen_string_literal: true

# puts 'comment is fine'
module Debugging
  MESSAGE = 'puts inside a string is fine'

  def self.call(value)
    puts value
    pp(value)
    value.to_s
  end
end
