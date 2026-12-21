# Upstream OpenTelemetry SDK for Ruby, in place of the datadog gem (ADAPT-EXISTING-CONFIG.md S-14, S-15).
# The SDK reads its configuration from the standard OTEL_* variables of the Deployment, such as OTEL_SERVICE_NAME,
# OTEL_RESOURCE_ATTRIBUTES, and OTEL_EXPORTER_OTLP_ENDPOINT (k8s-manifests/storedog-app/deployments/backend.yaml and
# worker.yaml).
require 'opentelemetry/sdk'
require 'opentelemetry/exporter/otlp'
require 'opentelemetry/instrumentation/all'

OpenTelemetry::SDK.configure do |c|
  # The datadog gem instrumented pg, active_support, redis, and, in the worker, sidekiq. use_all installs every
  # instrumentation whose library is loaded, including Rails, Rack, ActiveRecord, PG, Redis, and Sidekiq.
  c.use_all
end

# Server spans: opentelemetry-instrumentation-rails 0.38.0 doesn't support Rails 6.1, the version of this application,
# and fails to install, so it doesn't insert the Rack middleware. Insert it here, as the Rack instrumentation
# documents. Remove this line once the application runs a Rails version that opentelemetry-instrumentation-rails
# supports. https://github.com/open-telemetry/opentelemetry-ruby-contrib/tree/main/instrumentation/rack
Rails.application.config.middleware.insert_before(
  0, *OpenTelemetry::Instrumentation::Rack::Instrumentation.instance.middleware_args
)
