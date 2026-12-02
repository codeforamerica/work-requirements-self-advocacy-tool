# frozen_string_literal: true

require "opentelemetry/sdk"
require "opentelemetry/instrumentation/all"
require "opentelemetry/resource/detector"

# Traces go to the OpenTelemetry collector sidecar at OTEL_EXPORTER_OTLP_ENDPOINT, which
# forwards them to Datadog. Tracing is set up only when that endpoint is set. Otherwise
# the SDK is left unconfigured, so nothing is instrumented and no spans are sent anywhere.
# (A configured SDK with no exporter falls back to sending OTLP to localhost:4318.)
if ENV["OTEL_EXPORTER_OTLP_ENDPOINT"].present?
  require "opentelemetry/exporter/otlp"

  OpenTelemetry::SDK.configure do |c|
    # These are useful for filtering.
    c.service_name = ENV.fetch("OTEL_SERVICE_NAME", "getbenefitshelp-web")
    c.service_version = ENV["APP_VERSION"] if ENV["APP_VERSION"].present?

    c.resource = OpenTelemetry::SDK::Resources::Resource.create(
      "deployment.environment" => Rails.env.to_s,
      "service.namespace" => "getbenefitshelp"
    ).merge(OpenTelemetry::Resource::Detector::AWS.detect([:ecs, :eks]))

    # Instrument all supported libraries.
    c.use_all

    c.add_span_processor(
      OpenTelemetry::SDK::Trace::Export::BatchSpanProcessor.new(
        OpenTelemetry::Exporter::OTLP::Exporter.new
      )
    )
  end
end
