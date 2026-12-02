require "rails_helper"

RSpec.describe "Mixpanel browser snippet", type: :request do
  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("MIXPANEL_TOKEN").and_return("test_token")
  end

  it "loads Mixpanel when MIXPANEL_TOKEN is set" do
    get "/"

    expect(response.body).to include("mixpanel.init('test_token'")
  end

  it "does not load Mixpanel when MIXPANEL_TOKEN is not set" do
    allow(ENV).to receive(:[]).with("MIXPANEL_TOKEN").and_return(nil)

    get "/"

    expect(response.body).not_to include("mixpanel.init")
  end
end
