# frozen_string_literal: true

require "json"
require "socket"

RSpec.describe "workspaces (API contract 0.7.0)" do
  WS_A = "0b9f3c1e-1111-4a2b-9c3d-000000000001"
  WS_B = "0b9f3c1e-2222-4a2b-9c3d-000000000002"

  let(:client) { build_client }
  let(:workspace) do
    { id: WS_A, name: "Cliente Exemplo", externalId: "cli-1", monthlyLimit: 100,
      used: 3, remaining: 97, createdAt: "2026-12-25T12:00:00.000Z" }
  end

  def ok(data, status: 200)
    { status: status, body: { data: data }.to_json, headers: json_headers }
  end

  def page(items, next_cursor = nil)
    { status: 200,
      body: { data: items, pagination: { limit: 1, hasMore: !next_cursor.nil?, nextCursor: next_cursor } }.to_json,
      headers: json_headers }
  end

  # Every request made, as [path?query, Corvo-Workspace].
  def record(response = nil)
    sent = []
    stub_request(:any, /localhost:4000/).to_return do |request|
      sent << [request.uri.request_uri, request.headers["Corvo-Workspace"]]
      response ? response.call(request) : ok({})
    end
    sent
  end

  describe "resource" do
    it "creates with name only and answers a workspace" do
      stub = stub_request(:post, "#{BASE_URL}/v1/workspaces")
             .with(body: { name: "Cliente Exemplo" }.to_json, headers: { "X-Api-Key" => API_KEY })
             .to_return(ok(workspace, status: 201))

      data, error = client.workspaces.create(name: "Cliente Exemplo")

      expect(error).to be_nil
      expect(stub).to have_been_requested
      expect(data).to be_a(CorvoNfse::Types::Workspace)
      expect([data.id, data.remaining]).to eq([WS_A, 97])
      expect(a_request(:any, /localhost/).with { |r| r.headers.key?("Idempotency-Key") }).not_to have_been_made
    end

    it "creates with externalId, monthlyLimit and Idempotency-Key" do
      stub = stub_request(:post, "#{BASE_URL}/v1/workspaces")
             .with(body: { name: "Cliente Exemplo", externalId: "cli-1", monthlyLimit: 100 }.to_json,
                   headers: { "Idempotency-Key" => "cli-1", "Content-Type" => "application/json" })
             .to_return(ok(workspace))

      client.workspaces.create(name: "Cliente Exemplo", externalId: "cli-1", monthlyLimit: 100, idempotency_key: "cli-1")

      expect(stub).to have_been_requested
    end

    it "lists with filters and iterates every page" do
      first = stub_request(:get, "#{BASE_URL}/v1/workspaces?externalId=cli-1&limit=1")
              .to_return(page([workspace], "c2"))
      second = stub_request(:get, "#{BASE_URL}/v1/workspaces?externalId=cli-1&limit=1&cursor=c2")
               .to_return(page([workspace.merge(id: WS_B)]))

      list, = client.workspaces.list(externalId: "cli-1", limit: 1)
      ids = client.workspaces.iterate(externalId: "cli-1", limit: 1).map(&:id)

      expect(list.data.first).to be_a(CorvoNfse::Types::Workspace)
      expect(ids).to eq([WS_A, WS_B])
      expect(first).to have_been_requested.twice
      expect(second).to have_been_requested.once
    end

    it "gets one" do
      stub_request(:get, "#{BASE_URL}/v1/workspaces/#{WS_A}").to_return(ok(workspace))
      data, = client.workspaces.get(WS_A)
      expect(data.externalId).to eq("cli-1")
    end

    { "an absent monthlyLimit is not sent" => [{ name: "Novo nome" }, '{"name":"Novo nome"}'],
      "a nil monthlyLimit is sent as null" => [{ monthlyLimit: nil }, '{"monthlyLimit":null}'],
      "a number is sent as it is" => [{ monthlyLimit: 50, externalId: "cli-2" }, '{"monthlyLimit":50,"externalId":"cli-2"}'] }
      .each do |title, (params, json)|
        it "update: #{title}" do
          bodies = []
          stub_request(:patch, "#{BASE_URL}/v1/workspaces/#{WS_A}").to_return do |request|
            bodies << request.body
            ok(workspace)
          end

          client.workspaces.update(WS_A, **params)

          expect(bodies).to eq([json])
        end
      end

    it "reads the usage report with typed rows" do
      row = { id: WS_A, name: "Cliente Exemplo", externalId: nil, monthlyLimit: nil, used: 2, remaining: nil, isPrincipal: false }
      stub_request(:get, "#{BASE_URL}/v1/workspaces/usage")
        .to_return(ok({ periodStart: "2026-12-01T00:00:00Z", periodEnd: "2027-01-01T00:00:00Z",
                        included: 500, used: 2, remaining: 498, workspaces: [row] }))

      data, = client.workspaces.usage

      expect(data.remaining).to eq(498)
      expect(data.workspaces.first).to be_a(CorvoNfse::Types::WorkspaceUsageRow)
      expect(data.workspaces.first.isPrincipal).to be(false)
    end
  end

  describe "Corvo-Workspace" do
    it "is absent by default" do
      sent = record
      client.companies.get("c1")
      expect(sent.map(&:last)).to eq([nil])
    end

    it "comes from the client, and a per-call value wins" do
      sent = record
      bound = build_client(workspace_id: WS_A)
      bound.companies.get("c1")
      bound.companies.get("c1", workspace_id: WS_B)
      bound.companies.get("c1", workspace_id: nil)
      expect(sent.map(&:last)).to eq([WS_A, WS_B, WS_A])
    end

    it "with_workspace binds a copy and leaves the original alone" do
      sent = record
      bound = client.with_workspace(WS_A)
      bound.invoices.get("i1")
      bound.webhooks.deliveries.stats
      bound.with_workspace(WS_B).invoices.get("i1")
      client.invoices.get("i1")

      expect(sent.map(&:last)).to eq([WS_A, WS_A, WS_B, nil])
      expect([client.workspace_id, bound.workspace_id]).to eq([nil, WS_A])
      expect(bound.base_url).to eq(client.base_url)
    end

    it "is never sent on routes whose contract does not list it" do
      sent = record
      bound = build_client(workspace_id: WS_A)
      bound.workspaces.create(name: "Cliente Exemplo")
      bound.workspaces.list
      bound.workspaces.iterate.to_a
      bound.workspaces.get(WS_B)
      bound.workspaces.update(WS_B, name: "Outro")
      bound.workspaces.usage
      bound.plans.list
      bound.plans.get("solo")
      bound.plans.quote(10)
      bound.health.live
      bound.health.ready

      expect(sent.size).to eq(11)
      expect(sent.map(&:last).compact).to eq([])
    end

    it "refuses a blank id instead of falling back to the workspace of the key" do
      expect { build_client(workspace_id: "") }.to raise_error(ArgumentError)
      expect { client.with_workspace(nil) }.to raise_error(ArgumentError)
      expect { client.companies.get("c1", workspace_id: " ") }.to raise_error(ArgumentError)
    end

    it "is kept on every page, including a lazy enumerator" do
      sent = record(->(r) { r.uri.query.to_s.include?("cursor=c2") ? page([{}]) : page([{}], "c2") })
      build_client(workspace_id: WS_A).invoices.iterate.to_a
      enum = client.schedules.iterate_runs("s1", workspace_id: WS_B)
      enum.to_a

      expect(sent.map(&:last)).to eq([WS_A, WS_A, WS_B, WS_B])
    end

    it "is sent on uploads and downloads" do
      sent = record
      bound = client.with_workspace(WS_A)
      bound.certificates.upload("c1", "PKCS12", "secret")
      bound.invoices.pdf("i1")
      bound.imports.download_template
      client.invoices.xml("i1", workspace_id: WS_B)

      expect(sent.map(&:last)).to eq([WS_A, WS_A, WS_A, WS_B])
    end

    it "does not mix between threads sharing one client" do
      sent = Queue.new
      stub_request(:get, /localhost:4000/).to_return do |request|
        Thread.pass
        sent << [request.uri.path.split("/").last, request.headers["Corvo-Workspace"]]
        ok({})
      end

      threads = [WS_A, WS_B].flat_map do |id|
        bound = client.with_workspace(id)
        [Thread.new { 25.times { bound.companies.get("bound-#{id}") } },
         Thread.new { 25.times { client.companies.get("call-#{id}", workspace_id: id) } }]
      end
      threads.each(&:join)

      pairs = Array.new(sent.size) { sent.pop }
      expect(pairs.size).to eq(100)
      expect(pairs.reject { |path, header| path.end_with?(header) }).to eq([])
    end

    # A real socket: WebMock replaces Net::HTTP#request, so neither its retry of
    # an idempotent request nor connection sharing shows up with stubs.
    context "over a real connection" do
      around do |example|
        WebMock.allow_net_connect!
        example.run
      ensure
        WebMock.disable_net_connect!(allow_localhost: false)
      end

      def read_request(socket)
        head = +""
        while (line = socket.gets) && line != "\r\n"
          head << line
        end
        [head[%r{\AGET /v1/companies/(\S+)}, 1], head[/^corvo-workspace: (\S+)/i, 1]]
      end

      def reply(socket, data)
        body = { data: data }.to_json
        socket.write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n" \
                     "Content-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
        socket.close
      end

      def serve(handler)
        server = TCPServer.new("127.0.0.1", 0)
        acceptor = Thread.new { loop { handler.call(server.accept) } }
        yield build_client(base_url: "http://127.0.0.1:#{server.addr[1]}")
      ensure
        acceptor&.kill
        server&.close
      end

      it "keeps the workspace when Net::HTTP retries a dropped request" do
        seen = []
        handler = lambda do |socket|
          seen << read_request(socket).last
          seen.size == 1 ? socket.close : reply(socket, { id: "c1" })
        end

        serve(handler) do |real|
          _data, error = real.with_workspace(WS_A).companies.get("c1")
          expect(error).to be_nil
        end
        expect(seen).to eq([WS_A, WS_A])
      end

      it "gives each thread the answer of its own workspace" do
        handler = lambda do |socket|
          Thread.new do
            _id, header = read_request(socket)
            sleep 0.005
            reply(socket, { id: header })
          end
        end

        serve(handler) do |real|
          wrong = [WS_A, WS_B, WS_A, WS_B].map do |id|
            Thread.new do
              Array.new(10) { real.companies.get("c1", workspace_id: id) }
                   .reject { |data, error| error.nil? && data.id == id }
            end
          end.flat_map(&:value)
          expect(wrong).to eq([])
        end
      end
    end
  end

  describe "brace-less bodies keep working next to workspace_id:" do
    it "accepts loose keywords or a Hash" do
      sent = record
      client.webhooks.create(url: "https://exemplo.com/hook", events: [])
      client.webhooks.create({ url: "https://exemplo.com/hook", events: [] }, workspace_id: WS_A)
      client.invoices.calculate(amount: 10, workspace_id: WS_A)
      client.invoices.resubmit("i1", items: [])
      client.integration_connections.update_credentials("n1", apiKey: "k")
      client.imports.update_row("i1", 3, amount: 10)

      expect(sent.map(&:last)).to eq([nil, WS_A, WS_A, nil, nil, nil])
      expect(a_request(:post, "#{BASE_URL}/v1/invoices/calculate").with(body: '{"amount":10}')).to have_been_made
      expect(a_request(:patch, "#{BASE_URL}/v1/imports/i1/rows/3").with(body: '{"item":{"amount":10}}')).to have_been_made
    end

    it "still raises on a missing body or a stray keyword" do
      expect { client.webhooks.create }.to raise_error(ArgumentError)
      expect { client.invoices.calculate({ amount: 1 }, foo: 1) }.to raise_error(ArgumentError)
    end
  end

  describe "other 0.7.0 changes" do
    it "surfaces WORKSPACE_* errors like any API error" do
      stub_request(:post, "#{BASE_URL}/v1/workspaces")
        .to_return(status: 403, headers: json_headers,
                   body: { code: "ERROR_WORKSPACE_PLAN_REQUIRED", message: "Plano pago necessário", requestId: "r1" }.to_json)

      data, error = client.workspaces.create(name: "Cliente Exemplo")

      expect(data).to be_nil
      expect([error.status, error.code, error.request_id]).to eq([403, "ERROR_WORKSPACE_PLAN_REQUIRED", "r1"])
    end

    it "reads workspaceId of webhook events and deliveries, and shared quota" do
      event = CorvoNfse::Types::WebhookEvent.from_wire("id" => "e1", "workspaceId" => WS_A, "data" => {})
      delivery = CorvoNfse::Types::WebhookDelivery.from_wire("id" => "d1", "workspaceId" => WS_A, "payload" => { "id" => "e1" })
      quota = CorvoNfse::Types::QuotaStatus.from_wire("shared" => true, "reason" => "workspace_limit_reached")

      expect([event.workspaceId, delivery.workspaceId, delivery.payload["id"]]).to eq([WS_A, WS_A, "e1"])
      expect([quota.shared, quota.reason]).to eq([true, "workspace_limit_reached"])
    end
  end
end
