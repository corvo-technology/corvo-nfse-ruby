# frozen_string_literal: true

module CorvoNfse
  module Types
    # ---- Requests (NF-e, model 55, and NFC-e, model 65) ----------------------
    # Build the body with these types or with plain Hashes: both work.

    # Address of an NF-e recipient (all fields but +complement+ are required).
    # +cityCode+ is the IBGE code (7 digits), +zip+ the CEP (8 digits).
    NfeAddress = define_request(
      :street, :number, :complement, :district, :zip, :cityCode, :city, :state
    )

    # Recipient of an NF-e. +indIeDest+: 1 contributor (needs
    # +stateRegistration+), 2 exempt, 9 non-contributor.
    NfeRecipient = define_request(
      :taxId, :name, :indIeDest, :address, :stateRegistration, :email
    )

    # Recipient of an NFC-e. Everything is optional: the consumer can stay
    # anonymous below the limit of the state.
    NfceRecipient = define_request(:taxId, :name, :email, :address)

    # Simples Nacional tax data of one item. +csosn+: 102, 101, 400 or 500.
    # With 101 send +pCredSN+ (percent) or +vCredICMSSN+; with 500 the
    # informational +pST+, +vBCSTRet+, +vICMSSTRet+ and +vICMSSubstituto+.
    NfeItemTax = define_request(
      :csosn, :origin, :pisCst, :cofinsCst, :pCredSN, :vCredICMSSN,
      :pST, :vBCSTRet, :vICMSSTRet, :vICMSSubstituto
    )

    # One item. +ncm+ has 8 digits, +cfop+ 4 digits. Money values are numbers
    # with up to 2 decimals (+unitPrice+ up to 10); +tax+ is a NfeItemTax.
    NfeItem = define_request(
      :code, :description, :ncm, :cfop, :unit, :quantity, :unitPrice,
      :gtin, :cest, :discount, :freight, :insurance, :other, :vTotTrib, :tax
    )

    # Card data of a payment (only for +tPag+ 03, 04 and 17). +tpIntegra+: 1
    # integrated (needs +cnpj+ and +cAut+), 2 not integrated (the default).
    NfeCard = define_request(:tpIntegra, :cnpj, :tBand, :cAut)

    # One payment: +tPag+ is the means ("01" cash, "03" credit, "17" Pix...).
    NfePayment = define_request(:tPag, :amount, :card)

    # The marketplace of a sale: +cnpj+ of the platform and +id+, the seller id
    # there (+idCadIntTran+).
    NfeIntermediary = define_request(:cnpj, :id)

    # Body of +invoices.create+, +validate+ and +resubmit+ for an NF-e.
    # +options+ ({ type: "SCHEDULE"|"RECURRING", recurrence: {...} }) and
    # +competenceDate+ only schedule the note. +indPres+: 1 in person, 2
    # internet, 3 phone, 4 delivery, 5 in person outside the store, 9 other; the
    # API defaults to 2 with an +intermediary+ (NfeIntermediary), else 1.
    NfeRequest = define_request(
      :companyId, :recipient, :items, :payments, :natOp, :finNfe, :tpImp,
      :change, :additionalInfo, :externalId, :sendEmail, :competenceDate,
      :options, :indPres, :intermediary,
      wire_type: "nfe"
    )

    # Body for an NFC-e. +indPres+: 1 in person (default), 4 delivery, 5 in
    # person outside the store. +contingency+ issues off-line (the answer is a
    # NfceOfflineAccepted).
    NfceRequest = define_request(
      :companyId, :recipient, :items, :payments, :indPres, :change,
      :additionalInfo, :externalId, :sendEmail, :contingency,
      wire_type: "nfce"
    )

    # Body of +invoices.calculate+ for products (type "nfe" or "nfce").
    ProductCalculateRequest = define_request(:type, :companyId, :items, :recipient)

    # Body of +invoices.create_inutilization+.
    InutilizationRequest = define_request(
      :type, :companyId, :series, :start, :end, :justification
    )

    # ---- Responses ----------------------------------------------------------

    # Problem of a note the SEFAZ refused or could not answer. +type+:
    # validation, communication or configuration.
    NfeError = define_data(:type, :code, :message, :hint)

    # A warning of the fiscal engine, as +{ code, message }+.
    FiscalWarning = define_data(:code, :message, added: %i[step])

    # Cancellation or correction letter (CC-e) of an NF-e. +type+:
    # cancellation or correction; +status+: pending, pending_check,
    # registered or rejected.
    NfeEvent = define_data(
      :id, :documentId, :type, :tpEvento, :sequence, :status, :text, :protocol,
      :cStat, :xMotivo, :createdAt, :updatedAt
    )

    # One line of the timeline of an NF-e (+GET /invoices/{id}/events+).
    # +kind+: status or event.
    NfeTimelineEntry = define_data(
      :kind, :at, :status, :from, :tpEvento, :sequence, :eventId, :text,
      :cStat, :xMotivo
    )

    # An NF-e (+type+ "nfe") or NFC-e (+type+ "nfce"). +status+: queued,
    # contingency_pending, processing, authorized, rejected, denied,
    # retry_pending, reconciliation_required, manual_review, cancelling,
    # cancelled or discarded. +items+, +recipient+, +payment+ and +totals+
    # (+vProd+, +vDesc+, +vFrete+, +vSeg+, +vOutro+, +vNF+ as 2-place strings)
    # stay raw wire values; each item has a +fiscal+ hash with what the engine
    # filled (+vTotTrib+, +pCredSN+, +vCredICMSSN+, +icms500+...).
    # +fiscalEvents+ comes only on +invoices.get+ (NF-e).
    Nfe = define_data(
      :type, :id, :companyId, :environment, :model, :status, :series, :number,
      :accessKey, :issuedAt, :authorizedAt, :protocol, :cStat, :xMotivo, :natOp,
      :recipient, :items, :totals, :payment, :additionalInfo, :externalId,
      :cancelReason, :cancelRequestedAt, :documentsReady, :documentsReadyAt,
      :documentsStatus, :stage, :emailStatus, :emailSentAt, :attempt,
      :lastError, :nextCheckAt, :createdAt, :updatedAt,
      # Contingency (NFC-e off-line, NF-e through the SVC), NFC-e QR Code and
      # the correction letters.
      :emissionType, :contingencyAt, :contingencyDeadlineAt, :contingencyReason,
      :qrCode, :urlChave, :fiscalEvents
    ) do
      nested lastError: NfeError, fiscalEvents: NfeEvent
    end

    # Answer of an NF-e / NFC-e accepted for issuing (+invoices.create+,
    # +resubmit+). +replayed+ is true when the same Idempotency-Key and body
    # were sent before.
    NfeAccepted = define_data(:type, :id, :status, :replayed, added: %i[warnings]) do
      nested warnings: MeiLimitWarning
    end

    # Answer of an NFC-e issued in off-line contingency (HTTP 201): the note is
    # already numbered and signed, with the QR Code and the file links.
    NfceOfflineAccepted = define_data(
      :type, :id, :status, :replayed, :accessKey, :qrCode, :xmlUrl, :pdfUrl
    )

    # What +invoices.list(type: "all")+ shows of each document, whatever its
    # type (+type+ is nfse, nfe or nfce).
    InvoiceSummary = define_data(
      :id, :type, :companyId, :environment, :status, :number, :accessKey,
      :amount, :externalId, :issuedAt, :createdAt,
      added: %i[customerName description itemCount scheduledFor portalFlag errorCode errorMessage]
    )

    # A short line of an NF-e/NFC-e in +invoices.overview+ recent invoices.
    OverviewNfeItem = define_data(
      :id, :type, :companyId, :environment, :status, :number, :accessKey,
      :amount, :recipientName, :externalId, :authorizedAt, :createdAt
    )

    # Result of +invoices.validate+ (dry-run). +xml+ only with +include_xml+.
    NfeValidation = define_data(:valid, :accessKeyPreview, :xml, added: %i[warnings]) do
      nested warnings: MeiLimitWarning
    end

    # Request to void a range of numbers. +status+: pending, homologada or
    # rejected.
    NfeInutilization = define_data(
      :id, :companyId, :environment, :model, :series, :start, :end,
      :justification, :status, :protocol, :cStat, :xMotivo, :replayed,
      :createdAt, :updatedAt
    )

    # A range of skipped numbers waiting for an inutilization.
    NfeNumberGap = define_data(:companyId, :series, :start, :end)

    # Whether the company can issue NF-e/NFC-e (state registration checked at
    # the SEFAZ). +registrations+ is a list of raw hashes.
    NfeReadiness = define_data(
      :companyId, :ready, :status, :message, :stateRegistration,
      :suggestedStateRegistration, :registrations, :sefazCStat, :sefazReason,
      :missing, :checkedAt
    )

    # NF-e / NFC-e settings of a company (+GET/PUT /companies/{id}/nfe-settings+).
    NfeSettings = define_data(
      :companyId, :stateRegistration, :crt, :defaultSeries, :nfceDefaultSeries,
      :nfceAutoOffline, :defaultNatOp, :defaultCsosn, :pCredSN, :defaultOrigin,
      :defaultPisCst, :defaultCofinsCst, :enabledAt, :missing,
      :registrationWarning, :readiness
    ) do
      nested readiness: NfeReadiness
    end

    # Result of +dps_sequence.check+: what the national portal already used.
    DpsNumberingCheck = define_data(
      :series, :nextNumber, :usedNumbers, :suggestedNext, :moreMayBeUsed,
      :checkedAt
    )

    # Address of a saved customer (with the IBGE +cityCode+).
    CustomerAddress = define_data(
      :street, :number, :complement, :district, :zip, :cityCode, :city, :state
    )

    # Answer of +integration_operations.get+: the operation plus the service,
    # the last error and whether the e-mail goes out.
    IntegrationOperationDetail = define_data(
      :id, :connectionId, :provider, :environment, :operationKey,
      :commercialState, :fiscalStatus, :blockReason, :amountCents, :currency,
      :customer, :paidAt, :invoiceId, :createdAt, :updatedAt, :service,
      :lastError, :sendEmail,
      added: %i[remembersCustomer]
    )
  end
end
