# frozen_string_literal: true

module CorvoNfse
  module Resources
    # The monthly package (XML, PDF and a CSV summary) sent to the accountant.
    class AccountantPackage < Base
      SEND_MAPPER = ->(item) { Types::AccountantSend.from_wire(item) }

      def get(company_id, workspace_id: nil)
        @t.request("GET", base(company_id), type: Types::AccountantSettings, workspace_id: workspace_id)
      end

      # Set the accountant e-mail. +nil+ turns the monthly send off.
      def update(company_id, accountant_email, workspace_id: nil)
        @t.request(
          "PUT", base(company_id),
          json: { accountantEmail: accountant_email },
          type: Types::AccountantSettingsUpdate, workspace_id: workspace_id
        )
      end

      # Send the package of +month+ ("YYYY-MM") to the accountant now.
      def send_package(company_id, month:, workspace_id: nil)
        @t.request(
          "POST", "#{base(company_id)}/send",
          json: { month: month },
          type: Types::AccountantSendResult, workspace_id: workspace_id
        )
      end

      # Last 12 attempts to send the package. Returns an Array.
      def list_sends(company_id, workspace_id: nil)
        data, error = @t.request("GET", "#{base(company_id)}/sends", workspace_id: workspace_id)
        return [nil, error] if error

        [Array(data).map { |item| SEND_MAPPER.call(item) }, nil]
      end

      private

      def base(company_id)
        "/companies/#{Util.enc(company_id)}/accountant-package"
      end
    end

    # Month package of invoices (ZIP with xml/, pdf/ and resumo.csv).
    class InvoicePackage < Base
      # Count and total of the month, without building the ZIP.
      def summary(company_id, month:, workspace_id: nil)
        @t.request(
          "GET", "/companies/#{Util.enc(company_id)}/invoice-package/summary",
          query: { month: month }, type: Types::PackageSummary, workspace_id: workspace_id
        )
      end

      # Download the ZIP as a Types::DownloadedFile. +include+ is "xml", "pdf"
      # or "xml,pdf" (default: both).
      def download(company_id, month:, include: nil, workspace_id: nil)
        @t.request_raw(
          "GET", "/companies/#{Util.enc(company_id)}/invoice-package",
          query: { month: month, include: include }, workspace_id: workspace_id
        )
      end
    end
  end
end
