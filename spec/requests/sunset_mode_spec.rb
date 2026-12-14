require "rails_helper"

RSpec.describe "Sunset mode", type: :request do
  context "when SUNSET_MODE_ENABLED is true" do
    before do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("SUNSET_MODE_ENABLED").and_return("true")
    end

    it "shows the sunset page at the root in English" do
      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("The SNAP work rules form is no longer available")
      expect(response.body).to include('href="/es"')
    end

    it "shows the sunset page at the root in Spanish" do
      get "/es"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("El formulario sobre las reglas de trabajo de SNAP ya no está disponible")
      expect(response.body).to include('href="/en"')
      expect(response.body).to include("fue desarrollada por")
    end

    it "returns 404 for the rest of the site" do
      ["/about", "/es/privacy_policy", "/start_flow", "/screeners/sign_in", "/s/some_source"].each do |path|
        get path
        expect(response).to have_http_status(:not_found), "expected #{path} to 404"
      end
    end

    it "leaves links to hidden pages off the 404 page" do
      get "/about"

      expect(response.body).not_to include('href="/en/about"')
      expect(response.body).not_to include('href="/en/privacy_policy"')
    end

    it "keeps the health check and robots.txt" do
      get "/up"
      expect(response).to have_http_status(:ok)

      get "/robots.txt"
      expect(response).to have_http_status(:ok)
    end
  end

  context "when SUNSET_MODE_ENABLED is unset" do
    it "shows the existing homepage and pages" do
      get "/"
      expect(response.body).not_to include("The SNAP work rules form is no longer available")

      get "/about"
      expect(response).to have_http_status(:ok)
    end
  end
end
