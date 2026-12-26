# Changelog

## 0.7.0 (2026-12-25)

Updates the SDK to the public API contract 0.7.0 (128 operations, `spec/openapi.json`): workspaces. Additive: no public method was removed or renamed, and without a workspace the requests are the same as before.

### Added

- `client.workspaces`: `create` (optional `idempotency_key:`), `list`, `iterate`, `get`, `update` (`monthlyLimit: nil` removes the limit) and `usage`.
- `Corvo-Workspace`: `Client.new(workspace_id:)`, `client.with_workspace(id)` and `workspace_id:` on every method whose operation accepts the header.
- Types: `Workspace`, `WorkspaceUsageReport`, `WorkspaceUsageRow`, `WebhookEvent` (with `workspaceId`).
- `Types::WebhookDelivery`: `workspaceId`. `Types::QuotaStatus`: `shared`; `reason` can be `workspace_limit_reached`. `Types::CreditTransaction`: `source` can be `shared`.
- New error codes, delivered like any API error: `ERROR_WORKSPACE_*` and `ERROR_ACCOUNT_DELETION_PENDING`.

### Fixed

- A client shared between threads could raise, fail or mix up answers, because every request used one `Net::HTTP` object. Each request now has its own.

## 0.6.0 (2026-12-25)

Updates the SDK to the public API contract 0.6.0 (123 operations, `spec/openapi.json`), which also covers 0.5.0 and the MEI limit of the published 0.4.0, and includes the "Unreleased" notes of the API changelog. Additive: no public method was removed or renamed. Treat enum values and error codes as open strings.

### Added (12 operations)

- **NF-e marketplaces:** `nfe_marketplaces.list`, `save` and `remove`.
- **Office mode:** `settings.get` and `update`; `certificates.list_office` (plus `iterate_office`), `upload_office`, `replace_office` and `remove_office`; `companies.create_batch`.
- **MEI yearly limit:** `mei_limit.get` and `set_manual_revenue`.
- **Types:** `NfeIntermediary` (request), `NfeMarketplace`, `Settings`, `ProxyCertificate`, `ReplacedProxyCertificate`, `CompanyBatchResult`, `CompanyBatchResultItem`, `MeiLimit`, `MeiLimitWarning`, `SigningCertificate`, `InvoiceRequester`, `SavedForeignCustomer`.

### Changed (compatible)

New members of the types come last and default to `nil`, so existing `.new` calls keep working.

- `Types::NfeRequest`: `indPres` and `intermediary`.
- `Types::Invoice`: `type`, `certificate`, `authorizedBy`, `warnings`. `NfeAccepted` and `NfeValidation`: `warnings`.
- `Types::Company`: `openingDate`, `certificateId`, `dpsSeries`, `proxyStatus`, `proxyCheckedAt`, `proxyLastError`. `companies.list` and `iterate` accept `proxyStatus:`; `companies.update` takes `certificateId`.
- `Types::Certificate`: `purpose`; `companyId` can be nil.
- `Types::SavedCustomer`: `id` and `foreign`; `taxId` is nil for a customer abroad, and `customers.get`, `update` and `remove` accept the `id`. `customers.search` also matches the e-mail.
- `dps_sequence.set` accepts `series:`; `last_number:` is now optional.
- `invoices.send_email` accepts `regenerate_link:`.
- `Types::InvoiceSummary`: `customerName`, `description`, `itemCount`, `scheduledFor`, `portalFlag`, `errorCode`, `errorMessage`. `invoices.list(type: "all")` accepts `origin` `integration`, `schedule` or `import`.
- `Types::CnpjProfile`: `openingDate`, `cnae`, `secondaryCnaes`, `suggestedServiceCode`.
- `Types::ServiceTaxProfile`: `pisCofinsCst`, `approximateTaxRates`. `Types::PortalStatus`: `authorities`, `connection`. `Types::QuotaStatus`: `avulsoBalance`. `Types::CreditTransaction`: `metadata`. `Types::FiscalWarning`: `step`. `Types::IntegrationProvider`: `webhookEvents`. `Types::IntegrationOperationDetail`: `remembersCustomer`.
- Alphanumeric CNPJ is accepted wherever a CNPJ goes (the SDK sends it as given).

## 0.4.0 (2026-11-28)

Updates the SDK to the public API contract 0.4.0 (111 operations, `spec/openapi.json`): NF-e (model 55) and NFC-e (model 65). Additive: no public method was removed or renamed.

### Added (17 operations)

- **NF-e and NFC-e on the invoice routes.** `invoices.create` accepts `type: "nfe"` or `"nfce"` and answers `Types::NfeAccepted` (or `Types::NfceOfflineAccepted` for an NFC-e issued in contingency). New: `invoices.validate` (dry-run, `include_xml:`), `get_by_external_id`, `resubmit`, `correct` (correction letter, CC-e), `discard`, `sync`, `list_inutilizations`, `create_inutilization` and `number_gaps`.
- `companies.nfe_settings` (with `check: "sefaz"` for the live readiness) and `companies.update_nfe_settings`.
- On the 409 `EXTERNAL_ID_AMBIGUOUS` of `get_by_external_id`, `error.details` is the list of matching notes (`id`, `type`, `status`, `createdAt`).
- `dps_sequence.check` and `dps_sequence.confirm` (check the DPS numbering against the national portal).
- `integration_operations.list_pending`, `get`, `ignore` and `resolve`.
- **Types.** Request types (leave out what you do not set): `NfeRequest`, `NfceRequest`, `NfeItem`, `NfeItemTax`, `NfeRecipient`, `NfceRecipient`, `NfeAddress`, `NfePayment`, `NfeCard`, `ProductCalculateRequest`, `InutilizationRequest`. Response types: `Nfe`, `NfeAccepted`, `NfceOfflineAccepted`, `NfeEvent`, `NfeTimelineEntry`, `NfeError`, `FiscalWarning`, `NfeValidation`, `NfeInutilization`, `NfeNumberGap`, `NfeSettings`, `NfeReadiness`, `DpsNumberingCheck`, `InvoiceSummary`, `OverviewNfeItem`, `CustomerAddress`, `IntegrationOperationDetail`, `IntegrationOperationResolved`.
- Request bodies can be those types or plain Hashes (the transport turns the types into JSON).

### Changed (compatible)

- `invoices.get`, `invoices.cancel` and `invoices.overview` answer `Types::Nfe` (or `Types::OverviewNfeItem` in the overview) for an NF-e or NFC-e and the same `Types::Invoice` as before for an NFS-e. `invoices.cancel` takes `justification:` for an NF-e/NFC-e (`reason:` is no longer required by the method; the API still requires it for an NFS-e).
- `invoices.list` and `iterate` accept `type:` (`nfse`, `nfe`, `nfce`, `all`) and `origin:`; `externalId:` works for every type. `invoices.events` returns `Types::NfeTimelineEntry` items for an NF-e. `invoices.pdf` accepts `layout:` (`"80mm"` or `"a4"`, NFC-e).
- `invoices.calculate` accepts the product body (`type: "nfe"` or `"nfce"`); the answer is still the raw Hash.
- `service_favorites.list` accepts `kind:` (`service` or `product`); `create` takes the product fields. `Types::ServiceFavorite` has `kind`, `code`, `gtin`, `ncm`, `cest`, `cfop`, `unit`, `unitPrice`, `csosn` and `origin`.
- `Types::SavedCustomer` has `address`, `indIeDest` and `stateRegistration`; `customers.update` can send them.
- `schedules.list`, `iterate`, `runs` and `iterate_runs` accept `type:`; `Types::Schedule` has `type` (a schedule can issue an NF-e).
- `webhooks.deliveries.list` and `iterate` accept `invoice_id:`, `document_id:`, `event_type:` and `status:`; `Types::WebhookDelivery` has `invoiceId` and `documentId`.
- `Types::IntegrationOperation` has `connectionId`, `provider` and `environment`.
- `Webhooks::EVENTS` has 42 events (`nfe.document.*`, `nfce.document.*`, inutilization and contingency events added).

## 0.3.0 (2026-11-24)

Updates the SDK to the public API contract 0.3.0 (94 operations, `spec/openapi.json`).

### Breaking

- **`invoice_package.summary`**: `total` is now a decimal string such as `"1234.50"`, not a number.
- **`companies.update`** no longer sends `taxId` (the CNPJ is immutable; the contract removed it).
- **Nullable fields.** Company (`tradeName`, address fields, `municipalReg`, `defaultServiceCode`, tax rates) and invoice (`emailStatus`, `lastEmailStatus`, `cancellationReason`, `portalFlag`) fields can be `nil`; `invoices.calculate` `classification`, `applicability` and `calculation` can be `nil`. `nfseNumber`, `dpsNumber` and `DpsSequence#lastNumber` are integers. `error.details` in a batch result can be an Array of issues or a Hash. `billing.plan` `stripe_subscription` is a boolean and `pix_subscription` a Hash or `nil`.
- `invoices.send_email` and `imports.emit` send no body when called without parameters.

- **Plan slugs.** `developer`, `growth`, `scale` and `volume` no longer exist: the slugs are `free`, `solo`, `equipe`, `empresa` and `escala` (plus `self-hosted`). Read `slug` as an open string; docs and tests changed.
- **`invoices.create` with `options.type` `SCHEDULE`** no longer returns an invoice: it returns a `Types::Schedule` (snake_case fields). `RECURRING` (with `options.recurrence`) behaves the same way. `IMMEDIATE` still returns a `Types::Invoice`.
- **`credits.balance`**: `Types::CreditBalance` lost `tenantId`, `overageUnits` and `overageAmountCents`; it now has `balance`, `planRemaining`, `avulsoBalance` and `hardLimit`.
- **`billing.plan`**: `usage.overage_units` and `usage.overage_amount_cents` are gone; `usage.avulso_balance` is new, and `subscription` has `stripe_portal_available`, `stripe_subscription` and `pix_subscription`. A workspace without a plan answers 404 with `code` `NO_PLAN_ASSIGNED`.
- **Purchase preview** is `GET /credits/purchase/preview?units=N`: use `credits.preview_purchase(units:)`.
- **Types follow the contract exactly.** `Types::Invoice` lost `documentKeyVersion` and gained `substitutesInvoiceId`, `substitutionDescription` and `portalFlag`; `Types::Company` lost `deletedAt` and gained `simplesIssRate`, `simplesRate`, `municipalityAgreement` and `warnings`; `Types::InvoiceEvent` gained `source`, `portalEvent` and `portalNsu`; `Types::Webhook` gained `environment`.
- **Webhooks and environments.** A `corvo_test_` key can no longer see or reach live webhooks, deliveries and integration connections: use a `corvo_live_` key to manage live ones. Webhook URLs that resolve to private networks are refused by the API. `Webhooks::EVENTS` has 12 events (`nfse.invoice.taker_rejected` added).

### Added (53 operations)

- **Public plans endpoints** (no API key): `plans.list` (`GET /plans`) and `plans.get(slug)` (`GET /plans/{slug}`), both with `cycle:` (`monthly` or `annual`), returning `Types::PlanPrice` (`monthlyEquivalentCents`, `chargeTotalCents`; replaces `Types::PlanQuote`).

- `customers` (`search`, `iterate`, `get`, `update`, `remove`), `cnpj.lookup`, `service_favorites` (`list`, `create`, `remove`).
- `accountant_package` (`get`, `update`, `send_package`, `list_sends`) and `invoice_package` (`summary`, `download` ZIP).
- `invoices`: `substitute`, `overview`, `review`; `list`/`iterate` accept `customerTaxId`; `send_email` accepts `email:`.
- `schedules` (`list`, `iterate`, `get`, `update`, `pause`, `resume`, `cancel`, `runs`, `iterate_runs`).
- `imports` (`start` multipart, `list`, `get`, `emit`, `rows`, `iterate_rows`, `update_row`, `discard`, `download_template`, `download_errors`).
- `fiscal_profiles`, `service_tax_profiles`, `dps_sequence`, `fiscal_portal.status`.
- `integrations.list_providers`, `integration_connections` (12 methods) and `integration_operations` (`complete_customer`, `retry`).
- `credits.preview_purchase`; `Types::INVOICE_STATUSES` (the 10 statuses).
- Contract coverage test: `spec/openapi.json` is vendored and every operationId must be implemented and send the documented method, path, query, body and `Idempotency-Key`.
- `User-Agent: corvo-nfse-ruby/<version>` header; `CorvoNfse::API_CONTRACT_VERSION`.
- Types can declare nested typed members (`CnpjProfile#address`, `ImportJob#counters`, `Company#municipalityAgreement`, ...); everything else stays a raw wire hash.
- RuboCop lint in CI.

### Changed

- Multipart bodies are built as binary, so `.xlsx` files and certificates with non-UTF-8 bytes are sent intact.
- README rewritten for the new resources and the new plans.

## 0.2.0

First contract the SDKs were written for.
