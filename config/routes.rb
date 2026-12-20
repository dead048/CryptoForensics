Rails.application.routes.draw do
  get "/health", to: "shell#health"
  get "/ready", to: "shell#ready"
  scope "/api/v1", defaults: { format: :json } do
    match "/*path", to: "api#dispatch_request", via: [:get, :post], format: false
  end
  root "shell#index"
  get "/*path", to: "shell#index", format: false
end
