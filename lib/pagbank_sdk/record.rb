# frozen_string_literal: true

module PagBankSDK
  # Read-only view of one API object. `to_h` is the raw Hash, with String keys; an
  # absent field, or one in an unexpected shape, reads as nil.
  class Record
    # `path` is the JSON path of the value; it defaults to the reader name.
    def self.field(name, *path)
      keys = path.empty? ? [name.to_s] : path
      define_method(name) { read(keys) }
    end

    def initialize(data)
      @data = data.is_a?(Hash) ? data : {}
      freeze
    end

    def to_h
      @data
    end

    # Only identifiers and status: everything else may be personal or card data.
    def inspect
      shown = %i[id status].filter_map do |name|
        " #{name}=#{public_send(name).inspect}" if respond_to?(name)
      end
      "#<#{self.class.name}#{shown.join}>"
    end

    private

    def read(keys)
      keys.reduce(@data) { |value, key| value.is_a?(Hash) ? value[key] : nil }
    end
  end
end
