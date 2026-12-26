# frozen_string_literal: true

module CorvoNfse
  module Types
    # A workspace that uses your plan. +id+ is what +workspace_id:+ takes;
    # +monthlyLimit+ is in notes per billing period (nil = no limit) and
    # +remaining+ is nil without a limit.
    Workspace = define_data(:id, :name, :externalId, :monthlyLimit, :used, :remaining, :createdAt)

    # One workspace in the usage report. +isPrincipal+ marks the plan's own.
    WorkspaceUsageRow = define_data(
      :id, :name, :externalId, :monthlyLimit, :used, :remaining, :isPrincipal
    )

    # Notes used in the billing period. +included+ is nil with the key of a
    # workspace that uses the plan of another one.
    WorkspaceUsageReport = define_data(
      :periodStart, :periodEnd, :included, :used, :remaining, :workspaces
    ) do
      nested workspaces: WorkspaceUsageRow
    end
  end
end
