# frozen_string_literal: true

# Operations and fields added in API contracts 0.4.0 (MEI limit), 0.5.0 (office
# mode) and 0.6.0 (NF-e marketplaces): method, path, query, body, response and
# error of each. All data is fictitious.
RSpec.describe "resources added up to API contract 0.6.0" do
  let(:client) { build_client }
  let(:types) { CorvoNfse::Types }

  def ok(data, status: 200, pagination: nil)
    body = { data: data }
    body[:pagination] = pagination if pagination
    { status: status, body: body.to_json, headers: json_headers }
  end

  def failure(status, code)
    { status: status, body: { statusCode: status, code: code, message: "nope", requestId: "req_1" }.to_json, headers: json_headers }
  end

  def url(path)
    "#{BASE_URL}/v1#{path}"
  end

  def expect_error(result, status, code)
    data, error = result
    expect(data).to be_nil
    expect([error.status, error.code, error.request_id]).to eq([status, code, "req_1"])
  end

  let(:last_page) { { limit: 2, hasMore: false, nextCursor: nil } }
  let(:proxy) do
    { id: "cert_1", purpose: "proxy", status: "active", serialNumber: "01", issuer: "AC Exemplo",
      validFrom: "2026-01-01T00:00:00Z", validUntil: "2027-01-01T00:00:00Z",
      holderName: "Escritorio Exemplo", holderKind: "cnpj", companiesCount: 2, createdAt: "2026-01-01T00:00:00Z" }
  end

  describe "office certificates" do
    it "list_office sends the cursor and types the items" do
      stub = stub_request(:get, url("/certificates")).with(query: { limit: "2", cursor: "c1" })
                                                     .to_return(ok([proxy], pagination: last_page))
      page, error = client.certificates.list_office(limit: 2, cursor: "c1")
      expect(error).to be_nil
      expect(stub).to have_been_requested
      expect(page.data.first).to be_a(types::ProxyCertificate)
      expect(page.data.first.companiesCount).to eq(2)
    end

    it "iterate_office walks the pages" do
      stub_request(:get, url("/certificates")).to_return(ok([proxy], pagination: { limit: 1, hasMore: true, nextCursor: "n" }))
      stub_request(:get, url("/certificates?cursor=n")).to_return(ok([proxy], pagination: last_page))
      expect(client.certificates.iterate_office.to_a.length).to eq(2)
    end

    it "list_office returns the error" do
      stub_request(:get, url("/certificates")).to_return(failure(403, "ERROR_PERMISSION_DENIED"))
      expect_error(client.certificates.list_office, 403, "ERROR_PERMISSION_DENIED")
    end

    it "upload_office posts the multipart form" do
      stub = stub_request(:post, url("/certificates"))
             .with { |r| r.headers["Content-Type"].start_with?("multipart/form-data") && r.body.include?('name="password"') && r.body.include?('filename="escritorio.pfx"') }
             .to_return(ok(proxy, status: 201))
      cert, = client.certificates.upload_office("PKCS12", "senha", file_name: "escritorio.pfx")
      expect(stub).to have_been_requested
      expect(cert).to be_a(types::ProxyCertificate)
    end

    it "upload_office returns the error" do
      stub_request(:post, url("/certificates")).to_return(failure(409, "ERROR_CERTIFICATE_ALREADY_EXISTS"))
      expect_error(client.certificates.upload_office("PKCS12", "senha"), 409, "ERROR_CERTIFICATE_ALREADY_EXISTS")
    end

    it "replace_office posts to the certificate and reports the moved companies" do
      stub = stub_request(:post, url("/certificates/cert_1/replace"))
             .with { |r| r.body.include?('name="file"') }
             .to_return(ok(proxy.merge(movedCompanies: 2, holderChanged: false)))
      result, = client.certificates.replace_office("cert_1", "PKCS12", "senha")
      expect(stub).to have_been_requested
      expect([result.movedCompanies, result.holderChanged]).to eq([2, false])
    end

    it "replace_office returns the error" do
      stub_request(:post, url("/certificates/cert_1/replace")).to_return(failure(422, "ERROR_PROXY_MODE_DISABLED"))
      expect_error(client.certificates.replace_office("cert_1", "PKCS12", "senha"), 422, "ERROR_PROXY_MODE_DISABLED")
    end

    it "remove_office deletes and accepts 204" do
      stub = stub_request(:delete, url("/certificates/cert_1")).to_return(status: 204)
      expect(client.certificates.remove_office("cert_1")).to eq([nil, nil])
      expect(stub).to have_been_requested
    end

    it "remove_office returns the error" do
      stub_request(:delete, url("/certificates/cert_1")).to_return(failure(409, "ERROR_CERTIFICATE_IN_USE"))
      expect_error(client.certificates.remove_office("cert_1"), 409, "ERROR_CERTIFICATE_IN_USE")
    end
  end

  describe "companies" do
    it "create_batch posts the items and types each row" do
      stub = stub_request(:post, url("/companies/batch"))
             .with(body: { items: [{ cnpj: "11222333000181" }], certificateId: "cert_1" }.to_json)
             .to_return(ok({ created: 0, exists: 0, errors: 1, results: [{ cnpj: "11222333000181", status: "error", code: "SOMETHING_NEW" }] }))
      result, = client.companies.create_batch([{ cnpj: "11222333000181" }], certificate_id: "cert_1")
      expect(stub).to have_been_requested
      expect(result.results.first).to be_a(types::CompanyBatchResultItem)
      expect(result.results.first.code).to eq("SOMETHING_NEW")
    end

    it "create_batch returns the error" do
      stub_request(:post, url("/companies/batch")).to_return(failure(422, "ERROR_BATCH_TOO_LARGE"))
      expect_error(client.companies.create_batch([]), 422, "ERROR_BATCH_TOO_LARGE")
    end

    it "list and iterate filter by proxyStatus and keep unknown values" do
      stub = stub_request(:get, url("/companies")).with(query: { proxyStatus: "problem" })
                                                  .to_return(ok([{ id: "c1", proxyStatus: "brand_new", dpsSeries: "2" }], pagination: last_page))
      page, = client.companies.list(proxyStatus: "problem")
      expect([page.data.first.proxyStatus, page.data.first.dpsSeries]).to eq(%w[brand_new 2])
      expect(client.companies.iterate(proxyStatus: "problem").to_a.length).to eq(1)
      expect(stub).to have_been_requested.twice
    end

    it "update sends a null certificateId to detach" do
      stub = stub_request(:patch, url("/companies/c1")).with(body: '{"certificateId":null}').to_return(ok({ id: "c1" }))
      client.companies.update("c1", certificateId: nil)
      expect(stub).to have_been_requested
    end
  end

  describe "DPS series" do
    it "set can change only the series" do
      stub = stub_request(:put, url("/companies/c1/dps-sequence")).with(body: { series: "2" }.to_json)
                                                                  .to_return(ok({ series: "2", lastNumber: 0 }))
      sequence, = client.dps_sequence.set("c1", series: "2")
      expect(stub).to have_been_requested
      expect(sequence.series).to eq("2")
    end
  end

  describe "MEI limit" do
    it "get sends the year" do
      stub = stub_request(:get, url("/companies/c1/mei-limit")).with(query: { year: "2026" })
                                                               .to_return(ok({ applicable: true, year: 2026, status: "near", revenue: { total: 70_000 } }))
      limit, = client.mei_limit.get("c1", year: 2026)
      expect(stub).to have_been_requested
      expect(limit).to be_a(types::MeiLimit)
      expect(limit.revenue["total"]).to eq(70_000)
    end

    it "get returns the error" do
      stub_request(:get, url("/companies/c1/mei-limit")).to_return(failure(404, "ERROR_COMPANY_NOT_FOUND"))
      expect_error(client.mei_limit.get("c1"), 404, "ERROR_COMPANY_NOT_FOUND")
    end

    it "set_manual_revenue puts year and amount, including zero" do
      stub = stub_request(:put, url("/companies/c1/mei-limit/manual-revenue")).with(body: { year: 2026, amount: 0 }.to_json)
                                                                              .to_return(ok({ applicable: false, year: 2026 }))
      limit, = client.mei_limit.set_manual_revenue("c1", year: 2026, amount: 0)
      expect(stub).to have_been_requested
      expect(limit.applicable).to be(false)
    end

    it "set_manual_revenue returns the error" do
      stub_request(:put, url("/companies/c1/mei-limit/manual-revenue")).to_return(failure(422, "ERROR_VALIDATION"))
      expect_error(client.mei_limit.set_manual_revenue("c1", year: 2026, amount: -1), 422, "ERROR_VALIDATION")
    end
  end

  describe "NF-e marketplaces and intermediary" do
    let(:market) { { id: "m1", companyId: "c1", name: "Loja Exemplo", cnpj: "11222333000181", storeId: "loja-1", createdAt: "2026-12-16T00:00:00Z" } }

    it "list returns typed items" do
      stub_request(:get, url("/companies/c1/nfe-marketplaces")).to_return(ok([market]))
      list, = client.nfe_marketplaces.list("c1")
      expect(list.first).to be_a(types::NfeMarketplace)
      expect(list.first.storeId).to eq("loja-1")
    end

    it "list returns the error" do
      stub_request(:get, url("/companies/c1/nfe-marketplaces")).to_return(failure(404, "ERROR_COMPANY_NOT_FOUND"))
      expect_error(client.nfe_marketplaces.list("c1"), 404, "ERROR_COMPANY_NOT_FOUND")
    end

    it "save posts the marketplace" do
      input = { name: "Loja Exemplo", cnpj: "11222333000181", storeId: "loja-1" }
      stub = stub_request(:post, url("/companies/c1/nfe-marketplaces")).with(body: input.to_json).to_return(ok(market, status: 201))
      saved, = client.nfe_marketplaces.save("c1", **input)
      expect(stub).to have_been_requested
      expect(saved.id).to eq("m1")
    end

    it "save returns the error" do
      stub_request(:post, url("/companies/c1/nfe-marketplaces")).to_return(failure(409, "ERROR_MARKETPLACES_LIMIT"))
      expect_error(client.nfe_marketplaces.save("c1", name: "x", cnpj: "x", storeId: "xx"), 409, "ERROR_MARKETPLACES_LIMIT")
    end

    it "remove deletes by id" do
      stub_request(:delete, url("/companies/c1/nfe-marketplaces/m1")).to_return(ok({ deleted: true }))
      expect(client.nfe_marketplaces.remove("c1", "m1")).to eq([{ "deleted" => true }, nil])
    end

    it "remove returns the error" do
      stub_request(:delete, url("/companies/c1/nfe-marketplaces/m1")).to_return(failure(404, "ERROR_MARKETPLACE_NOT_FOUND"))
      expect_error(client.nfe_marketplaces.remove("c1", "m1"), 404, "ERROR_MARKETPLACE_NOT_FOUND")
    end

    it "NfeRequest sends indPres and intermediary only when set" do
      base = { companyId: "c1", items: [], payments: [] }
      plain = types::NfeRequest.new(**base).to_wire
      expect(plain.keys).not_to include("indPres", "intermediary")

      sale = types::NfeRequest.new(**base, indPres: 2, intermediary: types::NfeIntermediary.new(cnpj: "11222333000181", id: "loja-1"))
      stub = stub_request(:post, url("/invoices"))
             .with { |r| JSON.parse(r.body).values_at("indPres", "intermediary") == [2, { "cnpj" => "11222333000181", "id" => "loja-1" }] }
             .to_return(ok({ type: "nfe", id: "n1", status: "queued", warnings: [{ code: "MEI_LIMIT_EXCEEDED", message: "m" }] }, status: 202))
      accepted, = client.invoices.create(sale, idempotency_key: "k1")
      expect(stub).to have_been_requested
      expect(accepted.warnings.first).to be_a(types::MeiLimitWarning)
    end
  end

  describe "settings" do
    let(:settings) { { proxyMode: true, defaultDpsSeries: nil, effectiveDefaultDpsSeries: "2", proxyModeAvailable: true } }

    it "get returns the typed settings" do
      stub_request(:get, url("/settings")).to_return(ok(settings))
      result, = client.settings.get
      expect(result).to be_a(types::Settings)
      expect(result.effectiveDefaultDpsSeries).to eq("2")
    end

    it "get returns the error" do
      stub_request(:get, url("/settings")).to_return(failure(403, "ERROR_PERMISSION_DENIED"))
      expect_error(client.settings.get, 403, "ERROR_PERMISSION_DENIED")
    end

    it "update patches only what is given, keeping nil" do
      stub = stub_request(:patch, url("/settings")).with(body: '{"defaultDpsSeries":null}').to_return(ok(settings))
      client.settings.update(defaultDpsSeries: nil)
      expect(stub).to have_been_requested
    end

    it "update returns the error, keeping an unknown code" do
      stub_request(:patch, url("/settings")).to_return(failure(422, "ERROR_SOMETHING_NEW"))
      expect_error(client.settings.update(proxyMode: true), 422, "ERROR_SOMETHING_NEW")
    end
  end

  describe "new fields of existing operations" do
    it "types the certificate, requester and warnings of an invoice" do
      stub_request(:get, url("/invoices/i1")).to_return(ok({ type: "nfse", id: "i1", certificate: { id: "cert_1" }, authorizedBy: { type: "api_key", label: "Integracao" } }))
      invoice, = client.invoices.get("i1")
      expect(invoice.certificate).to be_a(types::SigningCertificate)
      expect(invoice.authorizedBy.label).to eq("Integracao")
      expect([invoice.type, invoice.warnings]).to eq(["nfse", nil])
    end

    it "reads a customer abroad by id" do
      stub_request(:get, url("/customers/8c2f0000-0000-4000-8000-000000000001"))
        .to_return(ok({ id: "8c2f0000-0000-4000-8000-000000000001", taxId: nil, foreign: { country: "US", noTaxIdReason: "exempt" } }))
      customer, = client.customers.get("8c2f0000-0000-4000-8000-000000000001")
      expect(customer.taxId).to be_nil
      expect(customer.foreign).to be_a(types::SavedForeignCustomer)
      expect(customer.foreign.country).to eq("US")
    end

    it "send_email can regenerate the link" do
      stub = stub_request(:post, url("/invoices/i1/email")).with(body: { regenerateLink: true }.to_json)
                                                           .to_return(ok({ emailId: "e1", status: "queued" }, status: 202))
      client.invoices.send_email("i1", regenerate_link: true)
      expect(stub).to have_been_requested
    end

    it "keeps building types without the new members" do
      certificate = types::Certificate.new(
        id: "1", companyId: "c", serialNumber: "s", issuer: "i", subject: "s", fingerprint: "f",
        validFrom: "a", validUntil: "b", status: "active", createdAt: "c"
      )
      expect(certificate.purpose).to be_nil
      expect(types::FiscalWarning.new("C", "m").step).to be_nil
    end
  end
end
