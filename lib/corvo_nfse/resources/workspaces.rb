# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Workspaces that use your plan: one for each company or client of your
    # system. They need a +full_access+ key. These routes never send
    # +Corvo-Workspace+, so they take no +workspace_id:+, even on a bound client.
    class Workspaces < Base
      MAPPER = ->(item) { Types::Workspace.from_wire(item) }

      # Needs an active paid plan (with a test key too). The result is a
      # Types::Workspace; no API key is created. The same +externalId+ or
      # +idempotency_key+ again answers the workspace already made, unchanged.
      def create(name:, externalId: nil, monthlyLimit: nil, idempotency_key: nil)
        body = { name: name, externalId: externalId, monthlyLimit: monthlyLimit }.compact
        @t.request(
          "POST", "/workspaces",
          json: body, idempotency_key: idempotency_key, type: Types::Workspace
        )
      end

      # Newest first. The workspace of the plan itself is not listed.
      def list(externalId: nil, limit: nil, cursor: nil)
        @t.list_page("/workspaces", { externalId: externalId, limit: limit, cursor: cursor }, mapper: MAPPER)
      end

      def iterate(externalId: nil, limit: nil, cursor: nil, &block)
        @t.iterate("/workspaces", { externalId: externalId, limit: limit, cursor: cursor }, mapper: MAPPER, &block)
      end

      def get(id)
        @t.request("GET", "/workspaces/#{Util.enc(id)}", type: Types::Workspace)
      end

      # +params+: name, externalId, monthlyLimit. A field you leave out is
      # unchanged; +monthlyLimit: nil+ sends null and removes the limit.
      def update(id, **params)
        @t.request("PATCH", "/workspaces/#{Util.enc(id)}", json: params, type: Types::Workspace)
      end

      # Notes used by the plan and by each workspace (Types::WorkspaceUsageReport).
      def usage
        @t.request("GET", "/workspaces/usage", type: Types::WorkspaceUsageReport)
      end
    end
  end
end
