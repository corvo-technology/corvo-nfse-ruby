# frozen_string_literal: true

# Behavior of the NF-e / NFC-e resources added in API contract 0.4.0: parsing,
# the invoice union by +type+, request types and filters. Method/path/query/body
# against the contract are checked for every operation in
# spec/contract/operations_spec.rb.
RSpec.describe "resources added in API contract 0.4.0" do
  let(:client) { build_client }
  let(:types) { CorvoNfse::Types }

  def body_of(data, extra = {})
    { data: data }.merge(extra).to_json
  end

  def nfe_doc(extra = {})
    {
      type: "nfe", id: "nfe_1", companyId: "c_1", environment: "test", model: 55, status: "authorized",
      series: 1, number: 7, accessKey: "3" * 44, natOp: "Venda", recipient: { taxId: "123", name: "Maria" },
      items: [{ code: "SKU1", fiscal: { vTotTrib: "1.00" } }], totals: { vProd: "10.00", vNF: "10.00" },
      payment: { payments: [{ tPag: "01", amount: "10.00" }] }, externalId: "order-1", documentsReady: true,
      lastError: nil, createdAt: "2026-11-27T10:00:00Z", updatedAt: "2026-11-27T10:00:00Z"
    }.merge(extra)
  end

  describe "request types" do
    it "leave out unset members, add the type and nest" do
      request = types::NfeRequest.new(
        companyId: "c_1", externalId: "order-1",
        recipient: types::NfeRecipient.new(
          taxId: "12345678909", name: "Maria", indIeDest: 9,
          address: types::NfeAddress.new(street: "Rua A", number: "1", district: "Centro", zip: "01310100", cityCode: "3550308", city: "Sao Paulo", state: "SP")
        ),
        items: [types::NfeItem.new(code: "SKU1", description: "Camiseta", ncm: "61091000", cfop: "5102", unit: "UN", quantity: 2, unitPrice: 10,
                                   tax: types::NfeItemTax.new(csosn: "101", pCredSN: 1.5))],
        payments: [types::NfePayment.new(tPag: "03", amount: 20, card: types::NfeCard.new(tpIntegra: 2))]
      )
      wire = request.to_wire
      expect(wire["type"]).to eq("nfe")
      expect(wire).not_to have_key("natOp")
      expect(wire["recipient"]["address"]["cityCode"]).to eq("3550308")
      expect(wire["items"][0]["tax"]).to eq({ "csosn" => "101", "pCredSN" => 1.5 })
      expect(wire["payments"][0]["card"]).to eq({ "tpIntegra" => 2 })
    end

    it "builds an NFC-e body and rejects unknown keywords" do
      request = types::NfceRequest.new(companyId: "c_1", indPres: 1, items: [], payments: [])
      expect(request.to_wire).to include("type" => "nfce", "indPres" => 1)
      expect { types::NfeItem.new(ncn: "1") }.to raise_error(ArgumentError, /unknown keyword/)
    end

    it "are sent as JSON by invoices.create" do
      stub_request(:post, "#{BASE_URL}/v1/invoices")
        .to_return(status: 202, body: body_of({ type: "nfe", id: "nfe_1", status: "queued" }), headers: json_headers)
      request = types::NfeRequest.new(companyId: "c_1", items: [], payments: [])
      data, error = client.invoices.create(request, idempotency_key: "k1")
      expect(error).to be_nil
      expect(data).to be_a(types::NfeAccepted)
      expect(data.id).to eq("nfe_1")
      expect(WebMock).to have_requested(:post, "#{BASE_URL}/v1/invoices")
        .with(headers: { "Idempotency-Key" => "k1" }, body: { "companyId" => "c_1", "items" => [], "payments" => [], "type" => "nfe" })
    end
  end

  describe "invoices union by type" do
    it "create returns NfceOfflineAccepted for a 201 contingency NFC-e" do
      stub_request(:post, "#{BASE_URL}/v1/invoices")
        .to_return(status: 201, body: body_of({ type: "nfce", id: "n_1", status: "contingency_pending", accessKey: "4" * 44, qrCode: "https://q", xmlUrl: "x", pdfUrl: "p" }), headers: json_headers)
      data, error = client.invoices.create({ type: "nfce", contingency: true }, idempotency_key: "k")
      expect(error).to be_nil
      expect(data).to be_a(types::NfceOfflineAccepted)
      expect(data.qrCode).to eq("https://q")
    end

    it "get returns an Nfe for nfe/nfce and an Invoice for an NFS-e" do
      stub_request(:get, "#{BASE_URL}/v1/invoices/nfe_1")
        .to_return(status: 200, body: body_of(nfe_doc(fiscalEvents: [{ id: "e1", type: "correction", sequence: 1, status: "pending" }], lastError: { type: "validation", code: "225", message: "x" })), headers: json_headers)
      data, error = client.invoices.get("nfe_1")
      expect(error).to be_nil
      expect(data).to be_a(types::Nfe)
      expect(data.model).to eq(55)
      expect(data.totals["vNF"]).to eq("10.00")
      expect(data.items[0]["fiscal"]["vTotTrib"]).to eq("1.00")
      expect(data.fiscalEvents[0]).to be_a(types::NfeEvent)
      expect(data.lastError).to be_a(types::NfeError)

      stub_request(:get, "#{BASE_URL}/v1/invoices/inv_1")
        .to_return(status: 200, body: body_of({ id: "inv_1", status: "authorized" }), headers: json_headers)
      nfse, = client.invoices.get("inv_1")
      expect(nfse).to be_a(types::Invoice)
    end

    it "get_by_external_id encodes the id and returns the 409 ambiguity as the error" do
      stub_request(:get, "#{BASE_URL}/v1/invoices/external/pedido%201042")
        .to_return(status: 200, body: body_of(nfe_doc(type: "nfce", model: 65, externalId: "pedido 1042")), headers: json_headers)
      data, error = client.invoices.get_by_external_id("pedido 1042")
      expect(error).to be_nil
      expect(data.type).to eq("nfce")

      stub_request(:get, "#{BASE_URL}/v1/invoices/external/dup")
        .to_return(status: 409, body: {
          statusCode: 409, code: "EXTERNAL_ID_AMBIGUOUS", message: "many",
          details: [
            { id: "a-1", type: "nfe", status: "authorized", createdAt: "2026-11-01T10:00:00.000Z" },
            { id: "a-2", type: "nfse", status: "issued", createdAt: "2026-11-02T10:00:00.000Z" }
          ]
        }.to_json, headers: json_headers)
      data, error = client.invoices.get_by_external_id("dup")
      expect(data).to be_nil
      expect(error.code).to eq("EXTERNAL_ID_AMBIGUOUS")
      expect(error.details.map { |m| m["id"] }).to eq(%w[a-1 a-2])
      expect(error.details.first).to include("type" => "nfe", "status" => "authorized", "createdAt" => "2026-11-01T10:00:00.000Z")
    end

    it "list maps by type and sends type, origin and externalId" do
      stub_request(:get, %r{#{BASE_URL}/v1/invoices\?.*type=nfe})
        .to_return(status: 200, body: body_of([nfe_doc], pagination: { limit: 1, hasMore: false, nextCursor: nil }), headers: json_headers)
      page, error = client.invoices.list(type: "nfe", externalId: "order-1", origin: "api")
      expect(error).to be_nil
      expect(page.data.first).to be_a(types::Nfe)
      expect(WebMock).to have_requested(:get, %r{/v1/invoices}).with(query: hash_including("type" => "nfe", "externalId" => "order-1", "origin" => "api"))

      stub_request(:get, %r{#{BASE_URL}/v1/invoices\?.*type=all})
        .to_return(status: 200, body: body_of([{ id: "x", type: "nfse", status: "authorized", amount: "10.00" }], pagination: { limit: 1, hasMore: false, nextCursor: nil }), headers: json_headers)
      page, = client.invoices.list(type: "all")
      expect(page.data.first).to be_a(types::InvoiceSummary)
    end

    it "cancel sends the justification for an NF-e and returns an Nfe" do
      stub_request(:post, "#{BASE_URL}/v1/invoices/nfe_1/cancel")
        .to_return(status: 202, body: body_of(nfe_doc(status: "cancelling")), headers: json_headers)
      data, error = client.invoices.cancel("nfe_1", justification: "Pedido cancelado pelo cliente antes da entrega")
      expect(error).to be_nil
      expect(data).to be_a(types::Nfe)
      expect(data.status).to eq("cancelling")
      expect(WebMock).to have_requested(:post, "#{BASE_URL}/v1/invoices/nfe_1/cancel")
        .with(body: { "justification" => "Pedido cancelado pelo cliente antes da entrega" })
    end

    it "events maps NF-e timeline entries and NFS-e events" do
      stub_request(:get, "#{BASE_URL}/v1/invoices/nfe_1/events")
        .to_return(status: 200, body: body_of([{ kind: "status", at: "2026-11-27T10:00:00Z", status: "authorized" }]), headers: json_headers)
      page, error = client.invoices.events("nfe_1")
      expect(error).to be_nil
      expect(page.data.first).to be_a(types::NfeTimelineEntry)
      expect(page.pagination).to be_nil
    end

    it "overview types NFS-e and NF-e recent invoices" do
      stub_request(:get, "#{BASE_URL}/v1/invoices/overview")
        .to_return(status: 200, body: body_of({ period: "7d", counts: {}, dailyActivity: [], recentInvoices: [{ id: "i1", status: "authorized" }, { id: "n1", type: "nfe", status: "authorized", recipientName: "Maria" }] }), headers: json_headers)
      data, error = client.invoices.overview
      expect(error).to be_nil
      expect(data.recentInvoices[0]).to be_a(types::Invoice)
      expect(data.recentInvoices[1]).to be_a(types::OverviewNfeItem)
    end

    it "pdf sends the NFC-e layout" do
      stub_request(:get, "#{BASE_URL}/v1/invoices/n_1/pdf?layout=a4")
        .to_return(status: 200, body: "%PDF", headers: { "Content-Type" => "application/pdf" })
      file, error = client.invoices.pdf("n_1", layout: "a4")
      expect(error).to be_nil
      expect(file.content).to eq("%PDF".b)
    end
  end

  describe "NF-e operations" do
    it "validate returns the dry-run result and 422 problems as the error" do
      stub_request(:post, "#{BASE_URL}/v1/invoices/validate?includeXml=true")
        .to_return(status: 200, body: body_of({ valid: true, accessKeyPreview: "5" * 44, xml: "<NFe/>" }), headers: json_headers)
      data, error = client.invoices.validate({ type: "nfce", companyId: "c_1" }, include_xml: true)
      expect(error).to be_nil
      expect(data).to be_a(types::NfeValidation)
      expect(data.xml).to eq("<NFe/>")

      stub_request(:post, "#{BASE_URL}/v1/invoices/validate")
        .to_return(status: 422, body: { statusCode: 422, code: "NFE_VALIDATION_FAILED", message: "no", details: [{ path: "items[1].ncm" }] }.to_json, headers: json_headers)
      data, error = client.invoices.validate({ type: "nfe" })
      expect(data).to be_nil
      expect(error.code).to eq("NFE_VALIDATION_FAILED")
    end

    it "resubmit, discard and sync" do
      stub_request(:put, "#{BASE_URL}/v1/invoices/nfe_1")
        .to_return(status: 200, body: body_of({ type: "nfe", id: "nfe_1", status: "queued", replayed: true }), headers: json_headers)
      data, = client.invoices.resubmit("nfe_1", { companyId: "c_1" })
      expect(data).to be_a(types::NfeAccepted)
      expect(data.replayed).to be(true)

      stub_request(:post, "#{BASE_URL}/v1/invoices/nfe_1/discard")
        .to_return(status: 200, body: body_of(nfe_doc(status: "discarded")), headers: json_headers)
      expect(client.invoices.discard("nfe_1").first.status).to eq("discarded")

      stub_request(:post, "#{BASE_URL}/v1/invoices/nfe_1/sync")
        .to_return(status: 200, body: body_of(nfe_doc), headers: json_headers)
      expect(client.invoices.sync("nfe_1").first).to be_a(types::Nfe)
    end

    it "correct sends the letter and returns the pending event" do
      stub_request(:post, "#{BASE_URL}/v1/invoices/nfe_1/corrections")
        .to_return(status: 202, body: body_of({ id: "e1", documentId: "nfe_1", type: "correction", tpEvento: "110110", sequence: 1, status: "pending" }), headers: json_headers)
      data, error = client.invoices.correct("nfe_1", "Corrigir o endereco de entrega")
      expect(error).to be_nil
      expect(data).to be_a(types::NfeEvent)
      expect(data.sequence).to eq(1)
      expect(WebMock).to have_requested(:post, "#{BASE_URL}/v1/invoices/nfe_1/corrections")
        .with(body: { "correction" => "Corrigir o endereco de entrega" })
    end

    it "inutilizations and number gaps" do
      inut = { id: "u1", companyId: "c_1", model: 55, series: 1, start: 10, end: 12, status: "pending" }
      stub_request(:post, "#{BASE_URL}/v1/invoices/inutilizations")
        .to_return(status: 202, body: body_of(inut), headers: json_headers)
      data, error = client.invoices.create_inutilization(
        types::InutilizationRequest.new(type: "nfe", companyId: "c_1", series: 1, start: 10, end: 12, justification: "Numeracao pulada por falha"),
        idempotency_key: "inut-1"
      )
      expect(error).to be_nil
      expect(data).to be_a(types::NfeInutilization)
      expect(data.end).to eq(12)
      expect(WebMock).to have_requested(:post, "#{BASE_URL}/v1/invoices/inutilizations")
        .with(headers: { "Idempotency-Key" => "inut-1" }, body: hash_including("type" => "nfe", "start" => 10))

      stub_request(:get, %r{#{BASE_URL}/v1/invoices/inutilizations\?})
        .to_return(status: 200, body: body_of([inut], pagination: { limit: 50, hasMore: false, nextCursor: nil }), headers: json_headers)
      page, = client.invoices.list_inutilizations(type: "nfe")
      expect(page.data.first).to be_a(types::NfeInutilization)

      stub_request(:get, %r{#{BASE_URL}/v1/invoices/number-gaps\?type=nfce})
        .to_return(status: 200, body: body_of([{ companyId: "c_1", series: 1, start: 3, end: 4 }]), headers: json_headers)
      gaps, error = client.invoices.number_gaps(type: "nfce")
      expect(error).to be_nil
      expect(gaps.first).to be_a(types::NfeNumberGap)
    end
  end

  describe "companies, dps_sequence and integrations" do
    it "reads and updates the NF-e settings" do
      settings = { companyId: "c_1", stateRegistration: "110042490114", defaultSeries: 1, nfceDefaultSeries: 1, defaultCsosn: "102", missing: [],
                   readiness: { companyId: "c_1", ready: true, status: "enabled", message: "ok", missing: [], registrations: [] } }
      stub_request(:get, "#{BASE_URL}/v1/companies/c_1/nfe-settings").to_return(status: 200, body: body_of(settings), headers: json_headers)
      data, error = client.companies.nfe_settings("c_1")
      expect(error).to be_nil
      expect(data).to be_a(types::NfeSettings)
      expect(data.readiness).to be_a(types::NfeReadiness)

      stub_request(:get, "#{BASE_URL}/v1/companies/c_1/nfe-settings?check=sefaz").to_return(status: 200, body: body_of(settings), headers: json_headers)
      _, error = client.companies.nfe_settings("c_1", check: "sefaz")
      expect(error).to be_nil
      expect(WebMock).to have_requested(:get, "#{BASE_URL}/v1/companies/c_1/nfe-settings?check=sefaz")

      stub_request(:put, "#{BASE_URL}/v1/companies/c_1/nfe-settings").to_return(status: 200, body: body_of(settings), headers: json_headers)
      client.companies.update_nfe_settings("c_1", nfceDefaultSeries: 2)
      expect(WebMock).to have_requested(:put, "#{BASE_URL}/v1/companies/c_1/nfe-settings").with(body: { "nfceDefaultSeries" => 2 })
    end

    it "dps_sequence check and confirm" do
      stub_request(:post, "#{BASE_URL}/v1/companies/c_1/dps-sequence/check")
        .to_return(status: 200, body: body_of({ series: "1", nextNumber: 5, usedNumbers: [5], suggestedNext: 6, moreMayBeUsed: false, checkedAt: "2026-11-27T10:00:00Z" }), headers: json_headers)
      data, = client.dps_sequence.check("c_1")
      expect(data).to be_a(types::DpsNumberingCheck)
      expect(data.suggestedNext).to eq(6)

      stub_request(:post, "#{BASE_URL}/v1/companies/c_1/dps-sequence/confirm")
        .to_return(status: 200, body: body_of({ series: "1", lastNumber: 6 }), headers: json_headers)
      seq, = client.dps_sequence.confirm("c_1")
      expect(seq.lastNumber).to eq(6)
      expect(WebMock).to have_requested(:post, "#{BASE_URL}/v1/companies/c_1/dps-sequence/confirm").with(body: nil)
    end

    it "integration operations: list_pending, get, ignore, resolve" do
      op = { id: "o1", connectionId: "n1", provider: "woovi", environment: "test", operationKey: "k", commercialState: "paid", fiscalStatus: "blocked", amountCents: 100, currency: "BRL" }
      stub_request(:get, %r{#{BASE_URL}/v1/integrations/operations\?}).to_return(status: 200, body: body_of([op]), headers: json_headers)
      list, = client.integration_operations.list_pending(environment: "test")
      expect(list.first).to be_a(types::IntegrationOperation)
      expect(list.first.provider).to eq("woovi")

      stub_request(:get, "#{BASE_URL}/v1/integrations/operations/o1")
        .to_return(status: 200, body: body_of(op.merge(service: { code: "01.01", description: "x" }, lastError: nil, sendEmail: true)), headers: json_headers)
      detail, = client.integration_operations.get("o1")
      expect(detail).to be_a(types::IntegrationOperationDetail)

      stub_request(:post, "#{BASE_URL}/v1/integrations/operations/o1/ignore").to_return(status: 200, body: body_of(op), headers: json_headers)
      expect(client.integration_operations.ignore("o1", reason: "teste").first).to be_a(types::IntegrationOperation)

      stub_request(:post, "#{BASE_URL}/v1/integrations/operations/o1/resolve")
        .to_return(status: 200, body: body_of({ outcome: "issued", operation: op }), headers: json_headers)
      resolved, = client.integration_operations.resolve("o1", sendEmail: false)
      expect(resolved.operation).to be_a(types::IntegrationOperation)
    end
  end

  describe "filters and extra fields" do
    it "service_favorites list takes kind and a product favorite keeps its item fields" do
      stub_request(:get, "#{BASE_URL}/v1/companies/c_1/service-favorites?kind=product")
        .to_return(status: 200, body: body_of([{ id: "f1", kind: "product", description: "Camiseta", ncm: "61091000", unitPrice: 10, csosn: "102" }]), headers: json_headers)
      list, error = client.service_favorites.list("c_1", kind: "product")
      expect(error).to be_nil
      expect(list.first.ncm).to eq("61091000")
      expect(list.first.kind).to eq("product")
    end

    it "saved customers carry the address, indIeDest and state registration" do
      address = { street: "Rua A", number: "1", district: "Centro", zip: "01310100", cityCode: "3550308", city: "Sao Paulo", state: "SP" }
      stub_request(:get, "#{BASE_URL}/v1/customers/123")
        .to_return(status: 200, body: body_of({ taxId: "123", name: "Maria", address: address, indIeDest: 9, stateRegistration: nil }), headers: json_headers)
      data, = client.customers.get("123")
      expect(data.address).to be_a(types::CustomerAddress)
      expect(data.address.cityCode).to eq("3550308")
      expect(data.indIeDest).to eq(9)
    end

    it "schedules filter by type and keep it on the schedule" do
      stub_request(:get, %r{#{BASE_URL}/v1/schedules\?}).to_return(status: 200, body: body_of([{ id: "s1", type: "nfe", kind: "once" }], pagination: { limit: 5, hasMore: false, nextCursor: nil }), headers: json_headers)
      page, = client.schedules.list(type: "nfe")
      expect(page.data.first.type).to eq("nfe")
      expect(WebMock).to have_requested(:get, %r{/v1/schedules}).with(query: hash_including("type" => "nfe"))
    end

    it "webhook deliveries filter by document and expose documentId" do
      stub_request(:get, %r{#{BASE_URL}/v1/webhooks/deliveries\?})
        .to_return(status: 200, body: body_of([{ id: "d1", eventType: "nfe.document.authorized", documentId: "nfe_1" }], pagination: { limit: 5, hasMore: false, nextCursor: nil }), headers: json_headers)
      page, = client.webhooks.deliveries.list(document_id: "nfe_1", event_type: "nfe.document.authorized", status: "sent")
      expect(page.data.first.documentId).to eq("nfe_1")
      expect(WebMock).to have_requested(:get, %r{/v1/webhooks/deliveries})
        .with(query: hash_including("document_id" => "nfe_1", "event_type" => "nfe.document.authorized", "status" => "sent"))
    end
  end
end
