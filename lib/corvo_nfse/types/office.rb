# frozen_string_literal: true

module CorvoNfse
  module Types
    # ---- Invoice and MEI limit -------------------------------------------------

    # The certificate that signed an invoice.
    SigningCertificate = define_data(:id)

    # Who asked for an invoice: the kind of requester and a label.
    InvoiceRequester = define_data(:type, :label)

    # +code+: MEI_LIMIT_EXCEEDED or MEI_LIMIT_TOLERANCE_EXCEEDED (open string).
    MeiLimitWarning = define_data(:code, :message)

    # Yearly MEI revenue limit of a company. When +applicable+ is false only
    # +year+ comes with it. +revenue+ is a raw hash (total, corvo, portal,
    # manual); +status+: ok, near, exceeded or tolerance_exceeded.
    MeiLimit = define_data(
      :applicable, :year, :openingDate, :limit, :toleranceLimit, :proportional,
      :revenue, :percentUsed, :remaining, :status, :note
    )

    # ---- Office mode ------------------------------------------------------------

    # Workspace settings of the office mode (+GET/PATCH /settings+).
    Settings = define_data(
      :proxyMode, :defaultDpsSeries, :effectiveDefaultDpsSeries, :proxyModeAvailable
    )

    # An office certificate, shared by several companies. +holderKind+: cpf,
    # cnpj or unknown; +status+: active, expired or revoked.
    ProxyCertificate = define_data(
      :id, :purpose, :status, :serialNumber, :issuer, :validFrom, :validUntil,
      :holderName, :holderKind, :companiesCount, :createdAt
    )

    # Answer of +certificates.replace_office+: the new certificate, how many
    # companies moved to it and whether the holder changed.
    ReplacedProxyCertificate = define_data(
      :id, :purpose, :status, :serialNumber, :issuer, :validFrom, :validUntil,
      :holderName, :holderKind, :companiesCount, :createdAt,
      :movedCompanies, :holderChanged
    )

    # One row of +companies.create_batch+. +status+: created, exists or error
    # (then +code+ and +message+ say why).
    CompanyBatchResultItem = define_data(:cnpj, :status, :companyId, :code, :message)

    # Answer of +companies.create_batch+: one +results+ entry per row, in order.
    CompanyBatchResult = define_data(:results, :created, :exists, :errors) do
      nested results: CompanyBatchResultItem
    end

    # ---- NF-e marketplaces ------------------------------------------------------

    # A platform the company sells on, to fill the NF-e +intermediary+.
    NfeMarketplace = define_data(:id, :companyId, :name, :cnpj, :storeId, :createdAt)
  end
end
