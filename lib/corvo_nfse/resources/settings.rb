# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Workspace settings of the office mode.
    class Settings < Base
      def get(workspace_id: nil)
        @t.request("GET", "/settings", type: Types::Settings, workspace_id: workspace_id)
      end

      # +params+: proxyMode, defaultDpsSeries (nil goes back to the default).
      # Omitted fields stay as they are.
      def update(workspace_id: nil, **params)
        @t.request("PATCH", "/settings", json: params, type: Types::Settings, workspace_id: workspace_id)
      end
    end
  end
end
