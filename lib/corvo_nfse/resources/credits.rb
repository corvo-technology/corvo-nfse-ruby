# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Credits — balance, plans, history, iterate_history, preview_purchase.
    class Credits < Base
      PLAN_MAPPER = ->(item) { Types::CreditPlan.from_wire(item) }
      TX_MAPPER = ->(item) { Types::CreditTransaction.from_wire(item) }

      def balance(workspace_id: nil)
        @t.request("GET", "/credits", type: Types::CreditBalance, workspace_id: workspace_id)
      end

      # Price a one-off purchase of +units+ notes (R$ 0,99 each, at least 3,
      # whole numbers). Buying is done in the dashboard.
      def preview_purchase(units:, workspace_id: nil)
        @t.request(
          "GET", "/credits/purchase/preview",
          query: { units: units },
          type: Types::PurchasePreview, workspace_id: workspace_id
        )
      end

      def plans(limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page("/credits/plans", { limit: limit, cursor: cursor }, mapper: PLAN_MAPPER, workspace_id: workspace_id)
      end

      def history(limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page("/credits/history", { limit: limit, cursor: cursor }, mapper: TX_MAPPER, workspace_id: workspace_id)
      end

      def iterate_history(limit: nil, cursor: nil, workspace_id: nil, &block)
        @t.iterate("/credits/history", { limit: limit, cursor: cursor }, mapper: TX_MAPPER, workspace_id: workspace_id, &block)
      end
    end
  end
end
