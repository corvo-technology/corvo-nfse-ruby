# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Scheduled and recurring invoices (created by +invoices.create+ with
    # +options.type+ SCHEDULE or RECURRING). Fields are snake_case. The
    # +nextCursor+ of the lists is the offset of the next page: pass it back
    # untouched.
    class Schedules < Base
      MAPPER = ->(item) { Types::Schedule.from_wire(item) }
      RUN_MAPPER = ->(item) { Types::ScheduleRun.from_wire(item) }

      # +status+: active, paused, completed or cancelled.
      # +type+ filters by what each run issues: "nfse" or "nfe".
      def list(status: nil, companyId: nil, type: nil, limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page("/schedules", query(status, companyId, limit, cursor, type), mapper: MAPPER, workspace_id: workspace_id)
      end

      def iterate(status: nil, companyId: nil, type: nil, limit: nil, cursor: nil, workspace_id: nil, &block)
        @t.iterate("/schedules", query(status, companyId, limit, cursor, type), mapper: MAPPER, workspace_id: workspace_id, &block)
      end

      def get(id, workspace_id: nil)
        @t.request("GET", "/schedules/#{Util.enc(id)}", type: Types::Schedule, workspace_id: workspace_id)
      end

      # Change a schedule; applies to the next runs only. +params+: anchorOn,
      # endsOn, frequency, invoice (fields merged over the stored invoice body).
      def update(id, workspace_id: nil, **params)
        @t.request("PATCH", "/schedules/#{Util.enc(id)}", json: params, type: Types::Schedule, workspace_id: workspace_id)
      end

      def pause(id, workspace_id: nil)
        @t.request("POST", "/schedules/#{Util.enc(id)}/pause", type: Types::Schedule, workspace_id: workspace_id)
      end

      # Resume a paused schedule at its next occurrence.
      def resume(id, workspace_id: nil)
        @t.request("POST", "/schedules/#{Util.enc(id)}/resume", type: Types::Schedule, workspace_id: workspace_id)
      end

      # Cancel a schedule (final).
      def cancel(id, workspace_id: nil)
        @t.request("POST", "/schedules/#{Util.enc(id)}/cancel", type: Types::Schedule, workspace_id: workspace_id)
      end

      # Log of every attempt to run the schedule, newest first.
      def runs(id, type: nil, limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page(
          "/schedules/#{Util.enc(id)}/runs",
          { type: type, limit: limit, cursor: cursor },
          mapper: RUN_MAPPER, workspace_id: workspace_id
        )
      end

      def iterate_runs(id, type: nil, limit: nil, cursor: nil, workspace_id: nil, &block)
        @t.iterate(
          "/schedules/#{Util.enc(id)}/runs",
          { type: type, limit: limit, cursor: cursor },
          mapper: RUN_MAPPER, workspace_id: workspace_id, &block
        )
      end

      private

      def query(status, company_id, limit, cursor, type)
        { status: status, companyId: company_id, type: type, limit: limit, cursor: cursor }
      end
    end
  end
end
