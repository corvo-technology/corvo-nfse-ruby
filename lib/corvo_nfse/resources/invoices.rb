# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Invoices: create, create_batch, calculate, validate, get, get_by_external_id,
    # list, iterate, events, pdf, xml, download_url, send_email, cancel,
    # substitute, overview, review, resubmit, correct, discard, sync,
    # list_inutilizations, create_inutilization and number_gaps.
    #
    # One set of routes serves three kinds of note, told apart by +type+: "nfse"
    # (service, the default and the only one when the field is missing), "nfe"
    # (goods, model 55) and "nfce" (sale to the consumer, model 65). Reads
    # answer a Types::Invoice for an NFS-e and a Types::Nfe for an NF-e or NFC-e.
    class Invoices < Base
      PRODUCT_TYPES = %w[nfe nfce].freeze

      INVOICE_MAPPER = ->(item) { Types::Invoice.from_wire(item) }
      EVENT_MAPPER = lambda do |item|
        item.is_a?(Hash) && item.key?("kind") ? Types::NfeTimelineEntry.from_wire(item) : Types::InvoiceEvent.from_wire(item)
      end
      # Reads that can answer either kind of note.
      ANY_MAPPER = lambda do |item|
        item.is_a?(Hash) && PRODUCT_TYPES.include?(item["type"]) ? Types::Nfe.from_wire(item) : Types::Invoice.from_wire(item)
      end
      LIST_MAPPERS = {
        "nfe" => ->(item) { Types::Nfe.from_wire(item) },
        "nfce" => ->(item) { Types::Nfe.from_wire(item) },
        "all" => ->(item) { Types::InvoiceSummary.from_wire(item) }
      }.freeze
      INUTILIZATION_MAPPER = ->(item) { Types::NfeInutilization.from_wire(item) }

      # Issue an invoice, or schedule one.
      #
      # Send +type: "nfe"+ (Types::NfeRequest) or +type: "nfce"+
      # (Types::NfceRequest) in the body to issue goods; +Idempotency-Key+ is
      # required for them. The result is then a Types::NfeAccepted (202), or a
      # Types::NfceOfflineAccepted for an NFC-e issued in contingency (201).
      #
      # With +options.type+ IMMEDIATE (the default) the result is a
      # Types::Invoice (202, status "queued"). With SCHEDULE or RECURRING it is
      # a Types::Schedule (snake_case fields): the note only exists when the
      # schedule runs (09:00 America/Sao_Paulo, Monday to Friday) and
      # +competenceDate+ is the date of the first run, from tomorrow on. RECURRING
      # needs +options.recurrence+ ({ frequency: "WEEKLY"|"BIWEEKLY"|"MONTHLY",
      # endsOn: }). Follow the runs with +schedules.runs+.
      def create(params, idempotency_key: nil, workspace_id: nil)
        data, error = @t.request(
          "POST", "/invoices",
          json: params,
          idempotency_key: idempotency_key, workspace_id: workspace_id
        )
        return [nil, error] if error
        return [nil, nil] if data.nil?

        [map_created(data), nil]
      end

      # Issue 1 to 50 invoices in one call, for one company or several.
      #
      # Each item takes the fields of +create+ plus an optional
      # +idempotencyKey+ (up to 255 characters); the Idempotency-Key header is
      # not used by this route. Items are checked one by one: valid ones are
      # saved together, invalid ones come back "rejected" and are not saved.
      # Match each result's +index+ to the item you sent, fix only the
      # rejected ones and send them again.
      def create_batch(invoices, workspace_id: nil)
        @t.request(
          "POST", "/invoices/batches",
          json: { invoices: invoices },
          type: Types::InvoiceBatchSummary, workspace_id: workspace_id
        )
      end

      # Estimate the taxes without issuing, storing or charging anything.
      # Same body as +create+; for products send +type: "nfe"+ or +"nfce"+ with
      # +items+ (Types::ProductCalculateRequest). A fiscal gap is not an error: the result has
      # +"status" => "blocked"+ with +"blocking"+ and +"pendingFields"+. Money
      # values are decimal strings. Returns the parsed JSON (a Hash).
      def calculate(params = OMITTED, workspace_id: nil, **fields)
        params = body_hash(params, fields)
        @t.request("POST", "/invoices/calculate", json: params, workspace_id: workspace_id)
      end

      # Dry-run of +create+ for an NF-e or NFC-e (same body, with +type+): runs
      # every check and the official layout, sends nothing to the SEFAZ and
      # charges nothing. The result is a Types::NfeValidation; +include_xml+
      # adds the preview XML. A problem answers 422 as the error, with the
      # fields in +error.details+.
      def validate(params, include_xml: nil, workspace_id: nil)
        @t.request(
          "POST", "/invoices/validate",
          json: params,
          query: { includeXml: include_xml },
          type: Types::NfeValidation, workspace_id: workspace_id
        )
      end

      # An NFS-e (Types::Invoice) or an NF-e / NFC-e (Types::Nfe).
      def get(id, workspace_id: nil)
        data, error = @t.request("GET", "/invoices/#{Util.enc(id)}", workspace_id: workspace_id)
        return [nil, error] if error

        [ANY_MAPPER.call(data), nil]
      end

      # Look up a note by your own +externalId+, for any type. The match is
      # exact. 404 when there is none; 409 +EXTERNAL_ID_AMBIGUOUS+ when more than
      # one note has it (use +list(externalId:)+ to see them).
      def get_by_external_id(external_id, workspace_id: nil)
        data, error = @t.request("GET", "/invoices/external/#{Util.enc(external_id)}", workspace_id: workspace_id)
        return [nil, error] if error

        [ANY_MAPPER.call(data), nil]
      end

      # +type+ is "nfse" (default), "nfe", "nfce" or "all" (one summary shape
      # for every type, Types::InvoiceSummary). +customerTaxId+ filters by the
      # customer's CPF or CNPJ (no punctuation; a CNPJ can have letters);
      # +externalId+ is an exact match for every type and is not unique; +origin+
      # is dashboard, api, integration, schedule or import (with +type: "all"+
      # only the last three).
      def list(companyId: nil, status: nil, from: nil, to: nil, externalId: nil,
               customerTaxId: nil, type: nil, origin: nil, limit: nil, cursor: nil, workspace_id: nil)
        query = {
          companyId: companyId, status: status, from: from, to: to,
          externalId: externalId, customerTaxId: customerTaxId, type: type,
          origin: origin, limit: limit, cursor: cursor
        }
        @t.list_page("/invoices", query, mapper: list_mapper(type), workspace_id: workspace_id)
      end

      def iterate(companyId: nil, status: nil, from: nil, to: nil, externalId: nil,
                  customerTaxId: nil, type: nil, origin: nil, limit: nil, cursor: nil, workspace_id: nil, &block)
        query = {
          companyId: companyId, status: status, from: from, to: to,
          externalId: externalId, customerTaxId: customerTaxId, type: type,
          origin: origin, limit: limit, cursor: cursor
        }
        @t.iterate("/invoices", query, mapper: list_mapper(type), workspace_id: workspace_id, &block)
      end

      # Counters and recent invoices of the tenant and environment. +period+
      # is "7d" (default) or "30d".
      def overview(period: nil, workspace_id: nil)
        data, error = @t.request("GET", "/invoices/overview", query: { period: period }, workspace_id: workspace_id)
        return [nil, error] if error

        [map_overview(data), nil]
      end

      # Replace an authorized invoice with a corrected one. Only +description+
      # (why, required), +service.description+, +purchaseOrder+ and +notes+ can
      # change. The result is the new invoice (202, queued).
      def substitute(id, params, idempotency_key: nil, workspace_id: nil)
        @t.request(
          "POST", "/invoices/#{Util.enc(id)}/substitute",
          json: params,
          idempotency_key: idempotency_key,
          type: Types::Invoice, workspace_id: workspace_id
        )
      end

      # Resolve invoices in +manual_review+ (up to 100): +action+ is "retry" or
      # "discard". The result has one +results+ entry (id, outcome) per invoice.
      def review(invoice_ids:, action:, workspace_id: nil)
        @t.request(
          "POST", "/invoices/review",
          json: { invoiceIds: invoice_ids, action: action },
          type: Types::InvoiceReviewResult, workspace_id: workspace_id
        )
      end

      # For an NFS-e: Types::InvoiceEvent items with pagination. For an NF-e or
      # NFC-e: Types::NfeTimelineEntry items (status changes and correction
      # letters), all in one page without pagination.
      def events(id, limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page(
          "/invoices/#{Util.enc(id)}/events",
          { limit: limit, cursor: cursor },
          mapper: EVENT_MAPPER, workspace_id: workspace_id
        )
      end

      # +layout+ is only for an NFC-e: "80mm" (default, thermal printer) or "a4".
      def pdf(id, layout: nil, workspace_id: nil)
        @t.request_raw("GET", "/invoices/#{Util.enc(id)}/pdf", query: { layout: layout }, workspace_id: workspace_id)
      end

      def xml(id, workspace_id: nil)
        @t.request_raw("GET", "/invoices/#{Util.enc(id)}/xml", workspace_id: workspace_id)
      end

      def download_url(id, format = "pdf", workspace_id: nil)
        @t.request(
          "POST", "/invoices/#{Util.enc(id)}/download-url",
          json: { format: format },
          type: Types::InvoiceDownloadUrl, workspace_id: workspace_id
        )
      end

      # Cancel an invoice. +reason+ is "issue_error", "service_not_provided"
      # or "other". +description+ (15 to 255 characters) is required to cancel
      # an authorized or processing invoice and optional for a queued one.
      #
      # A queued invoice is cancelled at once (status "cancelled"); an
      # authorized one moves to "cancelling" while the cancellation is
      # processed, and a processing one stays "processing" with
      # +cancellationRequestedAt+ set. Call +get+ later: "cancelled" when done,
      # or back to "authorized" with +lastErrorCode+ when it was rejected.
      #
      # For an NF-e or NFC-e send +justification:+ (15 to 255 characters)
      # instead of +reason+; the note moves to "cancelling" and the SEFAZ answer
      # comes by webhook. A NFC-e should be cancelled within 30 minutes of the
      # authorization. The result is a Types::Invoice or a Types::Nfe.
      def cancel(id, reason: nil, description: nil, justification: nil, workspace_id: nil)
        body = {}
        body[:reason] = reason unless reason.nil?
        body[:description] = description unless description.nil?
        body[:justification] = justification unless justification.nil?
        data, error = @t.request("POST", "/invoices/#{Util.enc(id)}/cancel", json: body, workspace_id: workspace_id)
        return [nil, error] if error

        [ANY_MAPPER.call(data), nil]
      end

      # Fix an NF-e or NFC-e in "rejected" and send it again (same body as
      # +create+ without +type+: the note keeps its own). It keeps the number and draws a new key. The
      # result is a Types::NfeAccepted (202, or 200 with +replayed+).
      def resubmit(id, params = OMITTED, workspace_id: nil, **fields)
        params = body_hash(params, fields)
        @t.request("PUT", "/invoices/#{Util.enc(id)}", json: params, type: Types::NfeAccepted, workspace_id: workspace_id)
      end

      # Send a correction letter (CC-e) for an NF-e in "authorized": +correction+
      # has 15 to 1000 characters and cannot change values, taxes, parties or
      # dates. Up to 20 letters per note. The result is a Types::NfeEvent in
      # "pending"; the answer comes by webhook (+nfe.document.corrected+). An
      # NFC-e has no correction letter (422 +INVOICE_OPERATION_NOT_SUPPORTED+).
      def correct(id, correction, workspace_id: nil)
        @t.request(
          "POST", "/invoices/#{Util.enc(id)}/corrections",
          json: { correction: correction },
          type: Types::NfeEvent, workspace_id: workspace_id
        )
      end

      # Give up an NF-e or NFC-e in "rejected" (final). Its number becomes a gap
      # that an inutilization closes.
      def discard(id, workspace_id: nil)
        @t.request("POST", "/invoices/#{Util.enc(id)}/discard", type: Types::Nfe, workspace_id: workspace_id)
      end

      # Ask the SEFAZ about a note in "reconciliation_required" or
      # "manual_review" and adopt the answer.
      def sync(id, workspace_id: nil)
        @t.request("POST", "/invoices/#{Util.enc(id)}/sync", type: Types::Nfe, workspace_id: workspace_id)
      end

      # Requests to void number ranges. +type+ ("nfe" or "nfce") is required.
      def list_inutilizations(type:, companyId: nil, status: nil, limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page(
          "/invoices/inutilizations",
          { type: type, companyId: companyId, status: status, limit: limit, cursor: cursor },
          mapper: INUTILIZATION_MAPPER, workspace_id: workspace_id
        )
      end

      # Void the numbers +start+ to +end+ of a +series+ that will never be used
      # (Types::InutilizationRequest or a Hash with +type+, +companyId+,
      # +series+, +start+, +end+ and +justification+, 15 to 255 characters). It
      # cannot be undone. The result is a Types::NfeInutilization ("pending";
      # the answer comes by webhook).
      def create_inutilization(params, idempotency_key: nil, workspace_id: nil)
        @t.request(
          "POST", "/invoices/inutilizations",
          json: params,
          idempotency_key: idempotency_key,
          type: Types::NfeInutilization, workspace_id: workspace_id
        )
      end

      # Gaps in the numbering waiting for an inutilization. +type+ is "nfe" or
      # "nfce". Returns an Array of Types::NfeNumberGap.
      def number_gaps(type:, companyId: nil, workspace_id: nil)
        data, error = @t.request(
          "GET", "/invoices/number-gaps", query: { type: type, companyId: companyId }, workspace_id: workspace_id
        )
        return [nil, error] if error

        [Array(data).map { |item| Types::NfeNumberGap.from_wire(item) }, nil]
      end

      # Send the invoice e-mail to the customer, or to +email+ instead.
      # +regenerate_link+ revokes the links of earlier e-mails.
      def send_email(id, email: nil, idempotency_key: nil, regenerate_link: nil, workspace_id: nil)
        body = {}
        body[:email] = email unless email.nil?
        body[:regenerateLink] = regenerate_link unless regenerate_link.nil?
        @t.request(
          "POST", "/invoices/#{Util.enc(id)}/email",
          json: body.empty? ? nil : body,
          idempotency_key: idempotency_key,
          type: Types::InvoiceEmailResult, workspace_id: workspace_id
        )
      end

      private

      def list_mapper(type)
        LIST_MAPPERS.fetch(type.to_s, INVOICE_MAPPER)
      end

      # +invoices.create+: a Schedule, an accepted NF-e/NFC-e or an Invoice.
      def map_created(data)
        return data unless data.is_a?(Hash)
        return Types::Schedule.from_wire(data) if data.key?("anchor_on")
        return Types::Invoice.from_wire(data) unless PRODUCT_TYPES.include?(data["type"])

        (data.key?("qrCode") ? Types::NfceOfflineAccepted : Types::NfeAccepted).from_wire(data)
      end

      # Recent invoices of the overview mix NFS-e (full) and NF-e/NFC-e (short).
      def map_overview(data)
        return data unless data.is_a?(Hash)

        overview = Types::InvoiceOverview.from_wire(data.merge("recentInvoices" => []))
        recent = Array(data["recentInvoices"]).map do |item|
          if item.is_a?(Hash) && PRODUCT_TYPES.include?(item["type"])
            Types::OverviewNfeItem.from_wire(item)
          else
            Types::Invoice.from_wire(item)
          end
        end
        overview.with(recentInvoices: recent)
      end
    end
  end
end
