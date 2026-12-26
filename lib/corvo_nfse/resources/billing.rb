# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Billing — plan, usage.
    class Billing < Base
      # Plan, subscription and usage (snake_case). 404 +NO_PLAN_ASSIGNED+ when
      # the workspace has no plan. +subscription+ has +stripe_portal_available+,
      # +stripe_subscription+ and +pix_subscription+; +usage+ has +avulso_balance+.
      def plan(workspace_id: nil)
        @t.request("GET", "/billing/plan", type: Types::BillingPlanResponse, workspace_id: workspace_id)
      end

      def usage(workspace_id: nil)
        @t.request("GET", "/billing/usage", type: Types::QuotaStatus, workspace_id: workspace_id)
      end
    end
  end
end
