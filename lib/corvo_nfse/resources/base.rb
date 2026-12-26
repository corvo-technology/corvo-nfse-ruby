# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Shared constructor for every resource namespace.
    class Base
      # Marks a positional body that was not given (see +body_hash+).
      OMITTED = Object.new.freeze
      private_constant :OMITTED

      def initialize(transport)
        @t = transport
      end

      private

      # A method with a positional Hash body and a +workspace_id:+ keyword would
      # reject the brace-less call (+create(url: "...")+) that worked before the
      # keyword existed. This rebuilds the Hash from the loose keywords.
      def body_hash(positional, fields)
        if positional.equal?(OMITTED)
          raise ArgumentError, "wrong number of arguments (missing the request body)" if fields.empty?

          return fields
        end
        raise ArgumentError, "unknown keywords: #{fields.keys.join(', ')}" unless fields.empty?

        positional
      end
    end
  end
end
