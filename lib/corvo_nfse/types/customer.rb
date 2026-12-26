# frozen_string_literal: true

module CorvoNfse
  module Types
    # Data of a saved customer abroad. +taxId+ is the NIF; without one,
    # +noTaxIdReason+ is "exempt" or "not_required".
    SavedForeignCustomer = define_data(
      :country, :taxId, :noTaxIdReason, :postalCode, :city, :region, :street,
      :number, :complement, :district
    )

    # A customer saved by a previous invoice (+/customers+). +email+ is nil when
    # none is known.
    # +address+ (Types::CustomerAddress), +indIeDest+ and +stateRegistration+ fill
    # the recipient of an NF-e.
    SavedCustomer = define_data(
      :taxId, :name, :email, :lastUsedAt, :createdAt, :updatedAt,
      :address, :indIeDest, :stateRegistration,
      # A customer abroad has +foreign+ set and a nil +taxId+: use +id+.
      added: %i[id foreign]
    ) do
      nested address: CustomerAddress, foreign: SavedForeignCustomer
    end

    # Address in the registry data of a CNPJ.
    PostalAddress = define_data(
      :street, :number, :complement, :district, :city, :state, :zip
    )

    # Registration data of a CNPJ (+GET /cnpj/{cnpj}+). +mei+, +simples+ and
    # +municipalityCode+ are nil when the registry does not say.
    CnpjProfile = define_data(
      :legalName, :tradeName, :active, :situation, :mei, :simples,
      :municipalityCode, :address,
      # +cnae+, +secondaryCnaes+ and +suggestedServiceCode+ are raw hashes
      # ("code", "description").
      added: %i[openingDate cnae secondaryCnaes suggestedServiceCode]
    ) do
      nested address: PostalAddress
    end
  end
end
