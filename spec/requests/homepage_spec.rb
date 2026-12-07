require "rails_helper"

RSpec.describe "Homepage", type: :request do
  describe "sunset alert" do
    it "tells visitors in English when the form closes and where to go after" do
      get "/en"

      expect(response).to have_http_status(:success)
      alert = Nokogiri::HTML(response.body).at_css(".alert")
      expect(alert).to be_present
      expect(alert.at_css("strong").text).to eq "You can use this form until December 18, 2026"
      expect(alert.text).to include "After that, your SNAP agency can answer your questions about the work rules."
    end

    it "tells visitors in Spanish when the form closes and where to go after" do
      get "/es"

      expect(response).to have_http_status(:success)
      alert = Nokogiri::HTML(response.body).at_css(".alert")
      expect(alert).to be_present
      expect(alert.at_css("strong").text).to eq "Todavía puede usar este formulario hasta el 18 de diciembre de 2026."
      expect(alert.text).to include "Después de esa fecha, su oficina de SNAP podrá responder sus preguntas sobre las reglas de trabajo."
    end
  end
end
