# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Companies — create, create_batch, get, update, remove, list, iterate and
    # the NF-e settings.
    class Companies < Base
      def create(workspace_id: nil, **params)
        @t.request("POST", "/companies", json: params, type: Types::Company, workspace_id: workspace_id)
      end

      # Office mode: register 1 to 100 companies from their CNPJ. Each item is
      # { cnpj:, regime:, aliquota: } (only +cnpj+ is required). Rows are handled
      # one by one; the result is a Types::CompanyBatchResult. +certificate_id+
      # is the office certificate they will all issue with.
      def create_batch(items, certificate_id: nil, workspace_id: nil)
        body = { items: items }
        body[:certificateId] = certificate_id unless certificate_id.nil?
        @t.request("POST", "/companies/batch", json: body, type: Types::CompanyBatchResult, workspace_id: workspace_id)
      end

      # +proxyStatus+ (office mode): unknown, ok or problem.
      def list(limit: nil, cursor: nil, proxyStatus: nil, workspace_id: nil)
        @t.list_page(
          "/companies",
          { limit: limit, cursor: cursor, proxyStatus: proxyStatus },
          mapper: ->(item) { Types::Company.from_wire(item) }, workspace_id: workspace_id
        )
      end

      def iterate(limit: nil, cursor: nil, proxyStatus: nil, workspace_id: nil, &block)
        @t.iterate(
          "/companies",
          { limit: limit, cursor: cursor, proxyStatus: proxyStatus },
          mapper: ->(item) { Types::Company.from_wire(item) }, workspace_id: workspace_id,
          &block
        )
      end

      def get(id, workspace_id: nil)
        @t.request("GET", "/companies/#{Util.enc(id)}", type: Types::Company, workspace_id: workspace_id)
      end

      # The CNPJ (+taxId+) cannot be changed, so it is not sent. +certificateId:+
      # picks the certificate the company issues with; nil detaches an office one.
      def update(id, workspace_id: nil, **params)
        params = params.reject { |key, _| key.to_s == "taxId" }
        @t.request("PATCH", "/companies/#{Util.enc(id)}", json: params, type: Types::Company, workspace_id: workspace_id)
      end

      def remove(id, workspace_id: nil)
        @t.request("DELETE", "/companies/#{Util.enc(id)}", workspace_id: workspace_id)
      end

      # NF-e / NFC-e settings of the company (series, default CSOSN, state
      # registration, readiness at the SEFAZ). Returns a Types::NfeSettings.
      # With +check: "sefaz"+ the API asks the SEFAZ now and fills +readiness+
      # with the live answer.
      def nfe_settings(id, check: nil, workspace_id: nil)
        @t.request(
          "GET", "/companies/#{Util.enc(id)}/nfe-settings",
          query: { check: check }, type: Types::NfeSettings, workspace_id: workspace_id
        )
      end

      # Change the NF-e / NFC-e settings. +params+: stateRegistration, crt,
      # defaultSeries, nfceDefaultSeries, nfceAutoOffline, defaultNatOp,
      # defaultCsosn, pCredSN, defaultOrigin, defaultPisCst, defaultCofinsCst.
      def update_nfe_settings(id, workspace_id: nil, **params)
        @t.request(
          "PUT", "/companies/#{Util.enc(id)}/nfe-settings",
          json: params, type: Types::NfeSettings, workspace_id: workspace_id
        )
      end
    end
  end
end
