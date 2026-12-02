require "rails_helper"

RSpec.describe "OpenTelemetry initializer" do
  let(:initializer) { Rails.root.join("config/initializers/opentelemetry.rb") }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("OTEL_EXPORTER_OTLP_ENDPOINT").and_return("http://localhost:4318")
    allow(OpenTelemetry::SDK).to receive(:configure)
  end

  it "sets up tracing when the collector endpoint is set" do
    load initializer

    expect(OpenTelemetry::SDK).to have_received(:configure)
  end

  it "does not set up tracing when the collector endpoint is not set" do
    allow(ENV).to receive(:[]).with("OTEL_EXPORTER_OTLP_ENDPOINT").and_return(nil)

    load initializer

    expect(OpenTelemetry::SDK).not_to have_received(:configure)
  end
end
