# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Customers saved by earlier invoices: search, iterate, get, update, remove.
    # +tax_id+ is a CPF or CNPJ without punctuation (a CNPJ can have letters);
    # for a customer abroad, pass its +id+ instead.
    class Customers < Base
      MAPPER = ->(item) { Types::SavedCustomer.from_wire(item) }

      # List saved customers, most recently used first. +search+ is part of the
      # name or of the e-mail, or the first digits of the CPF/CNPJ (or NIF of a
      # customer abroad). The +nextCursor+ of this list
      # is the offset of the next page: pass it back untouched.
      def search(search: nil, limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page("/customers", { search: search, limit: limit, cursor: cursor }, mapper: MAPPER, workspace_id: workspace_id)
      end

      def iterate(search: nil, limit: nil, cursor: nil, workspace_id: nil, &block)
        @t.iterate("/customers", { search: search, limit: limit, cursor: cursor }, mapper: MAPPER, workspace_id: workspace_id, &block)
      end

      def get(tax_id, workspace_id: nil)
        @t.request("GET", "/customers/#{Util.enc(tax_id)}", type: Types::SavedCustomer, workspace_id: workspace_id)
      end

      # Correct the +name+, +email+, +address+ (Hash with the IBGE +cityCode+),
      # +indIeDest+ or +stateRegistration+ of a saved customer; nil clears the
      # ones that can be cleared.
      def update(tax_id, workspace_id: nil, **params)
        @t.request("PATCH", "/customers/#{Util.enc(tax_id)}", json: params, type: Types::SavedCustomer, workspace_id: workspace_id)
      end

      # Forget a saved customer; issued invoices are not changed. Returns the
      # raw +{"deleted" => true}+ hash... or nil when the API answers no body.
      def remove(tax_id, workspace_id: nil)
        @t.request("DELETE", "/customers/#{Util.enc(tax_id)}", workspace_id: workspace_id)
      end
    end

    # CNPJ registry lookup.
    class Cnpj < Base
      # Registration data of a CNPJ (digits or formatted). Errors such as
      # +CNPJ_INVALID+ and +CNPJ_LOOKUP_UNAVAILABLE+ come back as the error.
      def lookup(cnpj, workspace_id: nil)
        @t.request("GET", "/cnpj/#{Util.enc(cnpj)}", type: Types::CnpjProfile, workspace_id: workspace_id)
      end
    end

    # Favorite services of a company.
    class ServiceFavorites < Base
      MAPPER = ->(item) { Types::ServiceFavorite.from_wire(item) }

      # All favorites of the company (a plain list, not paginated). Returns an
      # Array. +kind+ is "service" (default) or "product" (the items of an NF-e
      # and NFC-e).
      def list(company_id, kind: nil, workspace_id: nil)
        data, error = @t.request(
          "GET", "/companies/#{Util.enc(company_id)}/service-favorites", query: { kind: kind }, workspace_id: workspace_id
        )
        return [nil, error] if error

        [Array(data).map { |item| MAPPER.call(item) }, nil]
      end

      # +params+: description (required), kind ("service" or "product"), label,
      # serviceCode, municipalityCode, amountCents; for a product also ncm,
      # unitPrice, code, gtin, cest, cfop, unit, csosn and origin. Saving the
      # same description again updates the favorite.
      def create(company_id, workspace_id: nil, **params)
        @t.request(
          "POST", "/companies/#{Util.enc(company_id)}/service-favorites",
          json: params, type: Types::ServiceFavorite, workspace_id: workspace_id
        )
      end

      # Returns the raw +{"deleted" => true}+ hash.
      def remove(company_id, favorite_id, workspace_id: nil)
        @t.request(
          "DELETE",
          "/companies/#{Util.enc(company_id)}/service-favorites/#{Util.enc(favorite_id)}", workspace_id: workspace_id
        )
      end
    end
  end
end
