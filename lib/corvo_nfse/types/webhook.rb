# frozen_string_literal: true

module CorvoNfse
  module Types
    # A registered webhook endpoint.
    Webhook = define_data(:id, :url, :events, :active, :environment, :createdAt, :updatedAt)

    # A webhook as returned once at creation — includes the signing +secret+.
    WebhookWithSecret = define_data(
      :id, :url, :events, :active, :environment, :createdAt, :updatedAt, :secret
    )

    # One delivery attempt record for a webhook.
    WebhookDelivery = define_data(
      :id, :tenantId, :webhookConfigId, :eventType, :environment, :url, :payload,
      :statusCode, :responseBody, :errorMessage, :status, :durationMs,
      :retryCount, :nextRetryAt, :lastError, :createdAt,
      # The note the event is about: +invoiceId+ for an NFS-e, +documentId+ for
      # an NF-e or NFC-e.
      :invoiceId, :documentId,
      # +workspaceId+ only on the copy sent to the webhooks of the workspace
      # that pays: the workspace that uses its plan where the event happened.
      added: %i[workspaceId]
    )

    # The body Corvo posts to your endpoint (and +WebhookDelivery#payload+).
    # +data+ stays a raw Hash. +workspaceId+ is where the event happened; it is
    # nil only on events stored before contract 0.7.0.
    #
    #   event = CorvoNfse::Types::WebhookEvent.from_wire(JSON.parse(raw_body))
    WebhookEvent = define_data(:id, :type, :environment, :createdAt, :data, :workspaceId)

    # Aggregated delivery counters over a recent window.
    WebhookDeliveryStats = define_data(
      :total, :sent, :failed, :pending, :delayed
    )
  end
end
