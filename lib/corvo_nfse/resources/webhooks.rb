# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Nested ``/webhooks/deliveries`` sub-resource.
    class Deliveries < Base
      DELIVERY_MAPPER = ->(item) { Types::WebhookDelivery.from_wire(item) }

      # Filters: +invoice_id+ (an NFS-e) or +document_id+ (an NF-e or NFC-e),
      # +event_type+ (for example "nfe.document.authorized") and +status+
      # (pending, sent, delayed, failed or manual_retry).
      def list(hours: nil, environment: nil, invoice_id: nil, document_id: nil,
               event_type: nil, status: nil, limit: nil, cursor: nil, workspace_id: nil)
        query = {
          hours: hours, environment: environment, invoice_id: invoice_id,
          document_id: document_id, event_type: event_type, status: status,
          limit: limit, cursor: cursor
        }
        @t.list_page("/webhooks/deliveries", query, mapper: DELIVERY_MAPPER, workspace_id: workspace_id)
      end

      def iterate(hours: nil, environment: nil, invoice_id: nil, document_id: nil,
                  event_type: nil, status: nil, limit: nil, cursor: nil, workspace_id: nil, &block)
        query = {
          hours: hours, environment: environment, invoice_id: invoice_id,
          document_id: document_id, event_type: event_type, status: status,
          limit: limit, cursor: cursor
        }
        @t.iterate("/webhooks/deliveries", query, mapper: DELIVERY_MAPPER, workspace_id: workspace_id, &block)
      end

      def stats(hours: nil, environment: nil, workspace_id: nil)
        @t.request(
          "GET", "/webhooks/deliveries/stats",
          query: { hours: hours, environment: environment },
          type: Types::WebhookDeliveryStats, workspace_id: workspace_id
        )
      end

      def retry(delivery_id, workspace_id: nil)
        @t.request("POST", "/webhooks/deliveries/#{Util.enc(delivery_id)}/retry", workspace_id: workspace_id)
      end
    end

    # Webhooks — list, create, remove, test + nested deliveries.
    class Webhooks < Base
      WEBHOOK_MAPPER = ->(item) { Types::Webhook.from_wire(item) }

      attr_reader :deliveries

      def initialize(transport)
        super
        @deliveries = Deliveries.new(transport)
      end

      def list(limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page("/webhooks", { limit: limit, cursor: cursor }, mapper: WEBHOOK_MAPPER, workspace_id: workspace_id)
      end

      def iterate(limit: nil, cursor: nil, workspace_id: nil, &block)
        @t.iterate("/webhooks", { limit: limit, cursor: cursor }, mapper: WEBHOOK_MAPPER, workspace_id: workspace_id, &block)
      end

      # Create a webhook. The +secret+ is returned once, at creation.
      def create(params = OMITTED, workspace_id: nil, **fields)
        params = body_hash(params, fields)
        @t.request("POST", "/webhooks", json: params, type: Types::WebhookWithSecret, workspace_id: workspace_id)
      end

      def remove(id, workspace_id: nil)
        @t.request("DELETE", "/webhooks/#{Util.enc(id)}", workspace_id: workspace_id)
      end

      def test(id, workspace_id: nil)
        @t.request("POST", "/webhooks/#{Util.enc(id)}/test", workspace_id: workspace_id)
      end
    end
  end
end
