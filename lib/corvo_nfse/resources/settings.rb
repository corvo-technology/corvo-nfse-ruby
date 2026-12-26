# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Workspace settings of the office mode.
    class Settings < Base
      def get
        @t.request("GET", "/settings", type: Types::Settings)
      end

      # +params+: proxyMode, defaultDpsSeries (nil goes back to the default).
      # Omitted fields stay as they are.
      def update(**params)
        @t.request("PATCH", "/settings", json: params, type: Types::Settings)
      end
    end
  end
end
