# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Certificates — upload (multipart), list, remove. The +*_office+ methods
    # are for the office mode: an accountant certificate shared by many
    # companies (turn it on with +settings.update+).
    class Certificates < Base
      OFFICE_MAPPER = ->(item) { Types::ProxyCertificate.from_wire(item) }

      # Upload a PKCS#12 certificate (max 50 KiB). The SDK builds the form.
      def upload(company_id, file, password, file_name: "certificate.p12", workspace_id: nil)
        @t.request_form(
          "POST",
          "/companies/#{Util.enc(company_id)}/certificates",
          form(file, password, file_name),
          type: Types::Certificate, workspace_id: workspace_id
        )
      end

      def list(company_id, limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page(
          "/companies/#{Util.enc(company_id)}/certificates",
          { limit: limit, cursor: cursor },
          mapper: ->(item) { Types::Certificate.from_wire(item) }, workspace_id: workspace_id
        )
      end

      def remove(company_id, certificate_id, workspace_id: nil)
        @t.request(
          "DELETE",
          "/companies/#{Util.enc(company_id)}/certificates/#{Util.enc(certificate_id)}", workspace_id: workspace_id
        )
      end

      # The office certificates of the workspace (Types::ProxyCertificate).
      def list_office(limit: nil, cursor: nil, workspace_id: nil)
        @t.list_page("/certificates", { limit: limit, cursor: cursor }, mapper: OFFICE_MAPPER, workspace_id: workspace_id)
      end

      def iterate_office(limit: nil, cursor: nil, workspace_id: nil, &block)
        @t.iterate("/certificates", { limit: limit, cursor: cursor }, mapper: OFFICE_MAPPER, workspace_id: workspace_id, &block)
      end

      # Upload an office certificate (PKCS#12, max 50 KiB). Point companies to
      # it with +companies.update(id, certificateId:)+ or +companies.create_batch+.
      def upload_office(file, password, file_name: "certificate.p12", workspace_id: nil)
        @t.request_form(
          "POST", "/certificates", form(file, password, file_name),
          type: Types::ProxyCertificate, workspace_id: workspace_id
        )
      end

      # Replace an office certificate (for example at renewal): every company
      # using the old one moves to the new one. The result is a
      # Types::ReplacedProxyCertificate.
      def replace_office(certificate_id, file, password, file_name: "certificate.p12", workspace_id: nil)
        @t.request_form(
          "POST", "/certificates/#{Util.enc(certificate_id)}/replace",
          form(file, password, file_name),
          type: Types::ReplacedProxyCertificate, workspace_id: workspace_id
        )
      end

      # Remove an office certificate (204: no body). 409
      # +ERROR_CERTIFICATE_IN_USE+ while a company still issues with it.
      def remove_office(certificate_id, workspace_id: nil)
        @t.request("DELETE", "/certificates/#{Util.enc(certificate_id)}", workspace_id: workspace_id)
      end

      private

      def form(file, password, file_name)
        [
          ["file", file, "application/x-pkcs12", file_name],
          ["password", password]
        ]
      end
    end
  end
end
