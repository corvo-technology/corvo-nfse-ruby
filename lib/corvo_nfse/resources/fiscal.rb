# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Fiscal profile history of a company (tax regime, validity periods).
    class FiscalProfiles < Base
      MAPPER = ->(item) { Types::FiscalProfile.from_wire(item) }

      # Returns an Array of profiles (the history).
      def list(company_id)
        data, error = @t.request("GET", base(company_id))
        return [nil, error] if error

        [Array(data).map { |item| MAPPER.call(item) }, nil]
      end

      # Create a validity period (idempotent for an identical desired state).
      # +params+: taxRegime (required), simpleNational, simplesApuracao,
      # specialTaxRegime, ibsCbsRegularOption, ibsCbsRegularFrom, validFrom, confirm.
      def upsert(company_id, **params)
        @t.request("PUT", base(company_id), json: params, type: Types::FiscalProfile)
      end

      def approve(company_id, profile_id)
        @t.request(
          "POST", "#{base(company_id)}/#{Util.enc(profile_id)}/approve",
          type: Types::FiscalProfile
        )
      end

      private

      def base(company_id)
        "/companies/#{Util.enc(company_id)}/fiscal-profile"
      end
    end

    # Service tax classifications in the catalog of a company.
    class ServiceTaxProfiles < Base
      MAPPER = ->(item) { Types::ServiceTaxProfile.from_wire(item) }

      # Profiles effective on +date+ (YYYY-MM-DD, default today). Returns an Array.
      def list(company_id, date: nil)
        data, error = @t.request("GET", base(company_id), query: { date: date })
        return [nil, error] if error

        [Array(data).map { |item| MAPPER.call(item) }, nil]
      end

      # +params+: name, serviceCode, effectiveFrom (required) and the optional
      # classification fields.
      def create(company_id, **params)
        @t.request("POST", base(company_id), json: params, type: Types::ServiceTaxProfile)
      end

      def update(company_id, service_id, **params)
        @t.request(
          "PATCH", "#{base(company_id)}/#{Util.enc(service_id)}",
          json: params, type: Types::ServiceTaxProfile
        )
      end

      # Delete an expired, not yet approved profile.
      def remove(company_id, service_id)
        @t.request("DELETE", "#{base(company_id)}/#{Util.enc(service_id)}")
      end

      def approve(company_id, service_id)
        @t.request(
          "POST", "#{base(company_id)}/#{Util.enc(service_id)}/approve",
          type: Types::ServiceTaxProfile
        )
      end

      private

      def base(company_id)
        "/companies/#{Util.enc(company_id)}/service-tax-profiles"
      end
    end

    # DPS numbering of a company.
    class DpsSequence < Base
      def get(company_id)
        @t.request("GET", path(company_id), type: Types::DpsSequence)
      end

      # Continue the numbering from the last note issued in another system.
      # +last_number+ below the current one answers +DPS_NUMBER_BELOW_CURRENT+.
      # +series+ ("1" to "99999") changes only before the company reserves its
      # first DPS number (+ERROR_DPS_SERIES_LOCKED+ after that).
      def set(company_id, last_number: nil, series: nil)
        body = {}
        body[:lastNumber] = last_number unless last_number.nil?
        body[:series] = series unless series.nil?
        @t.request("PUT", path(company_id), json: body, type: Types::DpsSequence)
      end

      # Ask the national portal which DPS numbers were already used and get
      # the next free one (Types::DpsNumberingCheck).
      def check(company_id)
        @t.request("POST", "#{path(company_id)}/check", type: Types::DpsNumberingCheck)
      end

      # Confirm the numbering after +check+: continue from +last_number+, or
      # from the suggestion when it is left out.
      def confirm(company_id, last_number: nil)
        @t.request(
          "POST", "#{path(company_id)}/confirm",
          json: last_number.nil? ? nil : { lastNumber: last_number },
          type: Types::DpsSequence
        )
      end

      private

      def path(company_id)
        "/companies/#{Util.enc(company_id)}/dps-sequence"
      end
    end

    # Yearly revenue limit of a MEI company.
    class MeiLimit < Base
      # +year+ defaults to the current one (America/Sao_Paulo).
      def get(company_id, year: nil)
        @t.request("GET", path(company_id), query: { year: year }, type: Types::MeiLimit)
      end

      # Set what was billed outside Corvo in +year+. It replaces the previous
      # value; 0 clears it.
      def set_manual_revenue(company_id, year:, amount:)
        @t.request(
          "PUT", "#{path(company_id)}/manual-revenue",
          json: { year: year, amount: amount }, type: Types::MeiLimit
        )
      end

      private

      def path(company_id)
        "/companies/#{Util.enc(company_id)}/mei-limit"
      end
    end

    # Whether the national NFS-e portal is answering.
    class FiscalPortal < Base
      def status
        @t.request("GET", "/fiscal-portal/status", type: Types::PortalStatus)
      end
    end
  end
end
