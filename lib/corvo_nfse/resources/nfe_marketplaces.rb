# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Marketplaces a company sells on, to fill the NF-e +intermediary+.
    class NfeMarketplaces < Base
      MAPPER = ->(item) { Types::NfeMarketplace.from_wire(item) }

      # All marketplaces of the company (a plain list). Returns an Array.
      def list(company_id, workspace_id: nil)
        data, error = @t.request("GET", base(company_id), workspace_id: workspace_id)
        return [nil, error] if error

        [Array(data).map { |item| MAPPER.call(item) }, nil]
      end

      # +params+: name, cnpj, storeId (all required). The same CNPJ updates the
      # saved one; up to 30 per company (409 +ERROR_MARKETPLACES_LIMIT+).
      def save(company_id, workspace_id: nil, **params)
        @t.request("POST", base(company_id), json: params, type: Types::NfeMarketplace, workspace_id: workspace_id)
      end

      # Returns the raw +{"deleted" => true}+ hash.
      def remove(company_id, marketplace_id, workspace_id: nil)
        @t.request("DELETE", "#{base(company_id)}/#{Util.enc(marketplace_id)}", workspace_id: workspace_id)
      end

      private

      def base(company_id)
        "/companies/#{Util.enc(company_id)}/nfe-marketplaces"
      end
    end
  end
end
