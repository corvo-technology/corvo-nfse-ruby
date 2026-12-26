# frozen_string_literal: true

module CorvoNfse
  module Types
    # An NFS-e invoice through its lifecycle.
    Invoice = define_data(
      :id, :companyId, :tenantId, :environment,
      :emailSnapshot, :externalId, :idempotencyKey, :status, :customerSnapshot,
      :serviceSnapshot, :taxSnapshot, :amount, :currency, :competenceDate,
      :dpsId, :dpsSeries, :dpsNumber, :accessKey, :nfseNumber, :fiscalProvider,
      :fiscalSchemaVersion, :issuedAt, :authorizedAt, :lastErrorCode,
      :lastErrorMessage, :lastErrorProvider, :documentsReadyAt, :lastEmailStatus,
      :lastEmailSentAt, :createdAt, :updatedAt, :documentsStatus, :emailStatus,
      :stage, :scheduledFor,
      # Set only when declared on the invoice (BRL).
      :discount, :deduction,
      # Nil until a cancellation is requested.
      :cancellationReason, :cancellationDescription, :cancelledAt,
      :cancellationRequestedAt,
      # Set on a substitute invoice / by the national portal.
      :substitutesInvoiceId, :substitutionDescription, :portalFlag,
      # +certificate+ that signed, who asked for the note (+authorizedBy+) and
      # the MEI limit +warnings+.
      added: %i[certificate authorizedBy warnings type]
    ) do
      nested certificate: SigningCertificate, authorizedBy: InvoiceRequester, warnings: MeiLimitWarning
    end

    # The ten invoice statuses of the contract. Treat +status+ as an open string
    # anyway: new values can appear.
    INVOICE_STATUSES = %w[
      queued processing authorized rejected retry_pending
      reconciliation_required manual_review failed cancelling cancelled
    ].freeze

    # Outcome of one item of +invoices.create_batch+. +index+ is the item's
    # position in the request (from 0); +status+ is "accepted" (+invoice+ set)
    # or "rejected" (+error+ set: a Hash with "code", "message" and "details";
    # the item was not saved). +replayed+ is true when the item repeated an
    # +idempotencyKey+ already saved with the same content.
    InvoiceBatchResult = define_data(:index, :status, :replayed, :invoice, :error) do
      def self.from_wire(hash)
        return nil if hash.nil?

        src = hash.transform_keys(&:to_sym)
        new(
          index: src[:index], status: src[:status], replayed: src[:replayed],
          invoice: Invoice.from_wire(src[:invoice]), error: src[:error]
        )
      end
    end

    # Result of +invoices.create_batch+: one +results+ entry per item, in the
    # order sent.
    InvoiceBatchSummary = define_data(:total, :accepted, :rejected, :results) do
      def self.from_wire(hash)
        return nil if hash.nil?

        src = hash.transform_keys(&:to_sym)
        new(
          total: src[:total], accepted: src[:accepted], rejected: src[:rejected],
          results: (src[:results] || []).map { |item| InvoiceBatchResult.from_wire(item) }
        )
      end
    end

    # A status transition recorded for an invoice.
    InvoiceEvent = define_data(
      :id, :invoiceId, :fromStatus, :toStatus, :reason, :source, :portalEvent,
      :portalNsu, :createdAt
    )

    # Invoice counters of +GET /invoices/overview+. +counts+ and +dailyActivity+
    # stay raw wire hashes; +recentInvoices+ are typed.
    InvoiceOverview = define_data(
      :period, :from, :to, :timezone, :counts, :dailyActivity, :recentInvoices
    ) do
      nested recentInvoices: Invoice
    end

    # Result of +invoices.review+: +results+ is a list of raw hashes
    # (+id+, +outcome+ and, when skipped, +reason+).
    InvoiceReviewResult = define_data(:results)

    # Whether the national NFS-e portal is answering for this environment.
    # +authorities+ (NF-e) and +connection+ (what the probes see) are raw wire
    # values.
    PortalStatus = define_data(:available, :environment, :since, :retryAt, added: %i[authorities connection])

    # A time-limited signed download URL for a generated document.
    InvoiceDownloadUrl = define_data(
      :downloadUrl, :expiresAt, :fileName, :mimeType
    )

    # Result of triggering an invoice e-mail send.
    InvoiceEmailResult = define_data(:emailId, :status)
  end
end
