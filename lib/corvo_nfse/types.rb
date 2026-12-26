# frozen_string_literal: true

module CorvoNfse
  # Immutable wire-faithful data types.
  #
  # Every type is a +Data+ class whose members mirror the API wire format
  # exactly (camelCase where the wire is camelCase, snake_case where the wire
  # is snake_case — e.g. the billing payloads). The SDK never re-cases server
  # fields: +from_wire+ maps the parsed JSON onto the type by key, and +to_wire+
  # maps it back verbatim.
  module Types
    # Class-side helpers mixed into every type.
    module ModelMethods
      # Build an instance from a parsed wire hash (string keys). Missing keys
      # default to +nil+; unknown extra keys are ignored so the type tolerates
      # server-side additions.
      def from_wire(hash)
        return nil if hash.nil?

        src = hash.is_a?(Hash) ? hash.transform_keys(&:to_sym) : {}
        vals = members.to_h { |m| [m, src[m]] }
        nested_types.each do |name, type|
          value = vals[name]
          vals[name] =
            if value.is_a?(Array)
              value.map { |item| item.is_a?(Hash) ? type.from_wire(item) : item }
            elsif value.is_a?(Hash)
              type.from_wire(value)
            else
              value
            end
        end
        new(**vals)
      end

      # Members whose value is itself a typed object (or an array of them).
      # Call with a +{ member => Type }+ hash to declare, without arguments to
      # read. Members not declared here stay raw wire hashes.
      def nested(map = nil)
        @nested_types = map if map
        @nested_types || {}
      end

      def nested_types
        nested
      end
    end

    # Instance-side helpers mixed into every type.
    module InstanceMethods
      # Back to a wire-format hash (string keys), pass-through of values.
      def to_wire
        to_h.transform_keys(&:to_s)
      end
    end

    # Define an immutable request type (a body you send). Every member is
    # optional and +to_wire+ leaves out the ones that are +nil+, so only what
    # you set goes on the wire. +wire_type+ adds the +type+ discriminator
    # ("nfe" or "nfce") to the body.
    def self.define_request(*members, wire_type: nil)
      Data.define(*members) do
        define_method(:initialize) do |**given|
          unknown = given.keys - members
          raise ArgumentError, "unknown keyword: #{unknown.map(&:inspect).join(', ')}" unless unknown.empty?

          super(**members.to_h { |m| [m, given[m]] })
        end

        define_method(:to_wire) do
          body = {}
          members.each do |m|
            value = public_send(m)
            body[m.to_s] = Util.wire(value) unless value.nil?
          end
          body["type"] = wire_type if wire_type
          body
        end
      end
    end

    # Define an immutable wire type with the shared from_wire/to_wire helpers.
    #
    # +added+ are members a later API contract introduced. They go last and
    # default to +nil+, so code that builds the type without them keeps working.
    def self.define_data(*members, added: [], &blk)
      type = Data.define(*members, *added) do
        extend ModelMethods
        include InstanceMethods
        class_eval(&blk) if blk
      end
      return type if added.empty?

      defaults = added.to_h { |m| [m, nil] }
      type.prepend(Module.new do
        define_method(:initialize) { |**given| super(**defaults, **given) }
      end)
      type
    end
  end
end

require_relative "types/common"
require_relative "types/office"
require_relative "types/company"
require_relative "types/invoice"
require_relative "types/nfe"
require_relative "types/certificate"
require_relative "types/webhook"
require_relative "types/credits"
require_relative "types/billing"
require_relative "types/customer"
require_relative "types/schedule"
require_relative "types/import"
require_relative "types/integration"
require_relative "types/workspace"
