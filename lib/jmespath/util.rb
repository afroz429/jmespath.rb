# frozen_string_literal: true
module JMESPath
  # @api private
  module Util
    # Classes whose instances as_json returns unchanged. Integers are Fixnum
    # and Bignum before Ruby 2.4.
    JSON_SCALARS = {}.compare_by_identity
    [String, Symbol, Float, NilClass, TrueClass, FalseClass, 1.class, (2**64).class].each do |type|
      JSON_SCALARS[type] = true
    end
    JSON_SCALARS.freeze

    class << self
      # Determines if a value is false as defined by JMESPath:
      #
      #   https://github.com/jmespath/jmespath.site/blob/master/docs/proposals/improved-filters.rst#and-expressions-1
      #
      def falsey?(value)
        !value ||
          (value.respond_to?(:to_ary) && value.to_ary.empty?) ||
          (value.respond_to?(:to_hash) && value.to_hash.empty?) ||
          (value.respond_to?(:to_str) && value.to_str.empty?) ||
          (value.respond_to?(:entries) && !value.entries.any?)
        # final case necessary to support Enumerable and Struct
      end

      def as_json(value)
        if value.respond_to?(:to_ary)
          value.to_ary.map { |e| as_json(e) }
        elsif value.respond_to?(:to_hash)
          hash = {}
          value.to_hash.each_pair { |k, v| hash[k] = as_json(v) }
          hash
        elsif value.respond_to?(:to_str)
          value.to_str
        else
          value
        end
      end

      # Returns the result of as_json(left) == as_json(right) without
      # copying nested lists and objects.
      def json_equal?(left, right)
        if JSON_SCALARS[left.class]
          if JSON_SCALARS[right.class]
            left == right
          elsif right.respond_to?(:to_ary) || right.respond_to?(:to_hash)
            false
          else
            left == (right.respond_to?(:to_str) ? right.to_str : right)
          end
        elsif left.respond_to?(:to_ary)
          right.respond_to?(:to_ary) &&
            (left.equal?(right) || arrays_equal?(plain_array(left.to_ary), plain_array(right.to_ary)))
        elsif left.respond_to?(:to_hash)
          !right.respond_to?(:to_ary) && right.respond_to?(:to_hash) &&
            (left.equal?(right) || hashes_equal?(plain_hash(left.to_hash), plain_hash(right.to_hash)))
        else
          left = left.to_str if left.respond_to?(:to_str)
          if JSON_SCALARS[right.class]
            left == right
          elsif right.respond_to?(:to_ary) || right.respond_to?(:to_hash)
            # A string or a number never equals a list or an object.
            !left.is_a?(String) && !left.is_a?(Numeric) && left == as_json(right)
          else
            left == (right.respond_to?(:to_str) ? right.to_str : right)
          end
        end
      end

      # Returns the list or object that as_json would copy, without copying
      # what it contains. Returns other values unchanged.
      def json_container(value)
        if value.respond_to?(:to_ary)
          plain_array(value.to_ary)
        elsif value.respond_to?(:to_hash)
          plain_hash(value.to_hash)
        else
          value
        end
      end

      private

      def plain_array(value)
        value.instance_of?(Array) ? value : value.map { |element| element }
      end

      def plain_hash(value)
        return value if value.instance_of?(Hash) && !value.compare_by_identity?

        hash = {}
        value.each_pair { |key, element| hash[key] = element }
        hash
      end

      def arrays_equal?(left, right)
        size = left.size
        return false unless size == right.size

        i = 0
        while i < size
          value = left[i]
          other = right[i]
          return false unless value.equal?(other) || json_equal?(value, other)

          i += 1
        end
        true
      end

      def hashes_equal?(left, right)
        return false unless left.size == right.size

        keys = left.keys
        i = 0
        while i < keys.size
          key = keys[i]
          return false unless right.key?(key)

          value = left[key]
          other = right[key]
          return false unless value.equal?(other) || json_equal?(value, other)

          i += 1
        end
        true
      end
    end
  end
end
