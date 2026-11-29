# frozen_string_literal: true

require "openssl"

module CorvoNfse
  # Helpers for consuming Corvo webhooks.
  module Webhooks
    SIGNATURE_PATTERN = /\Asha256=([0-9a-f]{64})\z/

    # The events a webhook can subscribe to. +webhook.test+ is only sent by
    # +client.webhooks.test+ and cannot be subscribed.
    EVENTS = %w[
      nfse.invoice.authorized
      nfse.invoice.rejected
      nfse.invoice.failed
      nfse.invoice.reconciliation_required
      nfse.invoice.manual_review
      nfse.invoice.documents_ready
      nfse.invoice.email_sent
      nfse.invoice.email_failed
      nfse.invoice.fiscal_discrepancy
      nfse.invoice.cancelled
      nfse.invoice.cancellation_rejected
      nfse.invoice.taker_rejected
      nfe.document.authorized
      nfe.document.rejected
      nfe.document.denied
      nfe.document.failed
      nfe.document.reconciliation_required
      nfe.document.manual_review
      nfe.document.documents_ready
      nfe.document.email_sent
      nfe.document.email_failed
      nfe.document.cancelled
      nfe.document.cancellation_rejected
      nfe.document.corrected
      nfe.inutilization.completed
      nfe.inutilization.rejected
      nfce.document.authorized
      nfce.document.rejected
      nfce.document.denied
      nfce.document.failed
      nfce.document.reconciliation_required
      nfce.document.manual_review
      nfce.document.documents_ready
      nfce.document.email_sent
      nfce.document.email_failed
      nfce.document.cancelled
      nfce.document.cancellation_rejected
      nfce.inutilization.completed
      nfce.inutilization.rejected
      nfce.contingency.deadline_near
      nfe.contingency.entered
      nfe.contingency.exited
    ].freeze

    module_function

    # Verify an ``X-Corvo-Signature: sha256=<hex>`` header (HMAC-SHA256).
    #
    # Pass the raw request bytes — re-serialized JSON will not match the HMAC.
    # Comparison is constant-time via +OpenSSL.fixed_length_secure_compare+.
    #
    #   raw = request.body.read
    #   CorvoNfse::Webhooks.verify_signature(raw, headers["X-Corvo-Signature"], secret)
    def verify_signature(raw_body, signature_header, secret)
      return false unless signature_header.is_a?(String) && secret.is_a?(String) && !secret.empty?

      match = SIGNATURE_PATTERN.match(signature_header.strip)
      return false unless match

      body = raw_body.is_a?(String) ? raw_body : raw_body.to_s
      expected = OpenSSL::HMAC.hexdigest("SHA256", secret, body)
      constant_time_equals(match[1], expected)
    end

    def constant_time_equals(a, b)
      return false unless a.bytesize == b.bytesize

      OpenSSL.fixed_length_secure_compare(a, b)
    end
  end
end
