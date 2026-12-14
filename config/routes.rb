Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", :as => :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  constraints(->(_request) { ENV["SUNSET_MODE_ENABLED"] == "true" }) do
    scope "(:locale)", locale: /#{I18n.available_locales.join("|")}/ do
      get "/" => "sunset#index"
    end
    get "/robots.txt", to: "robots#show", format: :text
  end

  constraints(->(_request) { ENV["SUNSET_MODE_ENABLED"] != "true" }) do
    devise_for :screeners

    scope "(:locale)", locale: /#{I18n.available_locales.join("|")}/ do
      root "homepage#index"
      get "start_flow" => "homepage#create_screener"
      get "generate_pdf" => "pdf#generate_pdf"
      get "packet_pdf_preview" => "pdf_preview#packet"
      resource :privacy_policy, only: [:show], controller: "privacy_policy"
      resource :about, only: [:show], controller: "about"
      get "clear_flashes" => "application#clear_flashes"
      get "sign_out_and_redirect" => "application#sign_out_and_redirect"
      get "/robots.txt", to: "robots#show", format: :text
      Navigation::ScreenerNavigation.scoped_navigation_routes(self)
    end

    get(
      "(:base_path)/s/:intended_source",
      to: "homepage#redirect_without_source",
      as: :route_with_source
    )
  end

  match "/400", to: "errors#bad_request", via: :all
  match "/404", to: "errors#not_found", via: :all
  match "/500", to: "errors#internal_server_error", via: :all

  # A genuine routing match (rather than a RoutingError handled by config.exceptions_app)
  # so unmatched paths still pass through the full middleware stack, including
  # ActionDispatch::ContentSecurityPolicy::Middleware, which sits below
  # ActionDispatch::ShowExceptions and is otherwise skipped on the exceptions_app path.
  get "*unmatched_route", to: "errors#not_found"
end
