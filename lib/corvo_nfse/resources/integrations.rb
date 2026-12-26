# frozen_string_literal: true

module CorvoNfse
  module Resources
    # Payment platforms Corvo can connect to.
    class Integrations < Base
      MAPPER = ->(item) { Types::IntegrationProvider.from_wire(item) }

      # Returns an Array of providers.
      def list_providers(workspace_id: nil)
        data, error = @t.request("GET", "/integrations/providers", workspace_id: workspace_id)
        return [nil, error] if error

        [Array(data).map { |item| MAPPER.call(item) }, nil]
      end
    end

    # Connections to payment platforms. A key only sees connections of its own
    # environment (test or live).
    class IntegrationConnections < Base
      CONNECTION_MAPPER = ->(item) { Types::IntegrationConnection.from_wire(item) }
      RULE_MAPPER = ->(item) { Types::IntegrationRule.from_wire(item) }
      EVENT_MAPPER = ->(item) { Types::IntegrationEvent.from_wire(item) }
      OPERATION_MAPPER = ->(item) { Types::IntegrationOperation.from_wire(item) }

      # Returns an Array.
      def list(workspace_id: nil)
        list_of("/integrations/connections", CONNECTION_MAPPER, workspace_id: workspace_id)
      end

      # +params+: companyId, provider, credentials (required), environment,
      # activeFrom. The result carries +secrets+, shown only once.
      def create(workspace_id: nil, **params)
        @t.request(
          "POST", "/integrations/connections",
          json: params, type: Types::IntegrationConnectionCreated, workspace_id: workspace_id
        )
      end

      def get(id, workspace_id: nil)
        @t.request("GET", path(id), type: Types::IntegrationConnection, workspace_id: workspace_id)
      end

      # Check the credentials and identify the external account.
      def validate(id, workspace_id: nil)
        @t.request("POST", "#{path(id)}/validate", type: Types::IntegrationConnection, workspace_id: workspace_id)
      end

      # Replace credentials (for example a rotated API key).
      def update_credentials(id, credentials = OMITTED, workspace_id: nil, **fields)
        credentials = body_hash(credentials, fields)
        @t.request(
          "PUT", "#{path(id)}/credentials",
          json: { credentials: credentials }, type: Types::IntegrationConnection, workspace_id: workspace_id
        )
      end

      # Start issuing invoices automatically.
      def activate(id, workspace_id: nil)
        @t.request("POST", "#{path(id)}/activate", type: Types::IntegrationConnection, workspace_id: workspace_id)
      end

      # Stop issuing; events are still recorded.
      def pause(id, workspace_id: nil)
        @t.request("POST", "#{path(id)}/pause", type: Types::IntegrationConnection, workspace_id: workspace_id)
      end

      # Disconnect for good.
      def disconnect(id, workspace_id: nil)
        @t.request("POST", "#{path(id)}/disconnect", type: Types::IntegrationConnection, workspace_id: workspace_id)
      end

      # Returns an Array of rules.
      def list_rules(id, workspace_id: nil)
        list_of("#{path(id)}/rules", RULE_MAPPER, workspace_id: workspace_id)
      end

      # Replace every rule of the connection. +rules+ is an Array of rule hashes
      # (service, sendEmail, externalProductId, cancelOnRefund, allowAnonymousCustomer).
      def replace_rules(id, rules, workspace_id: nil)
        data, error = @t.request("PUT", "#{path(id)}/rules", json: { rules: rules }, workspace_id: workspace_id)
        return [nil, error] if error

        [Array(data).map { |item| RULE_MAPPER.call(item) }, nil]
      end

      # Recent events received (an Array).
      def list_events(id, limit: nil, workspace_id: nil)
        list_of("#{path(id)}/events", EVENT_MAPPER, limit: limit, workspace_id: workspace_id)
      end

      # Recent operations (sales) and their invoice status (an Array).
      def list_operations(id, limit: nil, workspace_id: nil)
        list_of("#{path(id)}/operations", OPERATION_MAPPER, limit: limit, workspace_id: workspace_id)
      end

      private

      def path(id)
        "/integrations/connections/#{Util.enc(id)}"
      end

      def list_of(url, mapper, limit: nil, workspace_id: nil)
        data, error = @t.request("GET", url, query: { limit: limit }, workspace_id: workspace_id)
        return [nil, error] if error

        [Array(data).map { |item| mapper.call(item) }, nil]
      end
    end

    # Operations (sales) of a connection.
    class IntegrationOperations < Base
      # Sales still waiting for something (a customer, a retry...) in the
      # environment of the key. +environment+ is "test" or "live"; +limit+ is
      # 1 to 100 (default 50). Returns an Array of Types::IntegrationOperation.
      def list_pending(environment: nil, limit: nil, workspace_id: nil)
        data, error = @t.request(
          "GET", "/integrations/operations", query: { environment: environment, limit: limit }, workspace_id: workspace_id
        )
        return [nil, error] if error

        [Array(data).map { |item| Types::IntegrationOperation.from_wire(item) }, nil]
      end

      # One operation with its service, last error and e-mail choice.
      def get(id, workspace_id: nil)
        @t.request(
          "GET", "/integrations/operations/#{Util.enc(id)}",
          type: Types::IntegrationOperationDetail, workspace_id: workspace_id
        )
      end

      # Do not issue an invoice for this sale. +reason+ is required.
      def ignore(id, reason:, workspace_id: nil)
        @t.request(
          "POST", "/integrations/operations/#{Util.enc(id)}/ignore",
          json: { reason: reason }, type: Types::IntegrationOperation, workspace_id: workspace_id
        )
      end

      # Fill what the sale lacks and issue. +params+: customer, service,
      # sendEmail. The result is a Types::IntegrationOperationResolved.
      def resolve(id, workspace_id: nil, **params)
        @t.request(
          "POST", "/integrations/operations/#{Util.enc(id)}/resolve",
          json: params, type: Types::IntegrationOperationResolved, workspace_id: workspace_id
        )
      end

      # Fill in the customer of an operation waiting for it. +params+: taxId
      # (required), name, email.
      def complete_customer(id, workspace_id: nil, **params)
        @t.request(
          "PATCH", "/integrations/operations/#{Util.enc(id)}/customer",
          json: params, type: Types::IntegrationOperation, workspace_id: workspace_id
        )
      end

      # Try to issue the invoice of the operation again.
      def retry(id, workspace_id: nil)
        @t.request(
          "POST", "/integrations/operations/#{Util.enc(id)}/retry",
          type: Types::IntegrationOperationRetry, workspace_id: workspace_id
        )
      end
    end
  end
end
