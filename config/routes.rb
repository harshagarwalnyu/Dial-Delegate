Rails.application.routes.draw do
  resources :calls
  resources :business_contacts
  resources :call_requests do
    get :schedule, on: :member
    post :book_schedule, on: :member
    member do
      patch :confirm
      patch :cancel
    end
    resources :calls, only: :show
  end
  resources :users
  resource :session, only: %i[new create destroy]
  resource :account, only: %i[edit update]
  resource :update_preferences, only: %i[show update]
  resource :subscription, only: %i[show destroy] do
    post :resume
    post :billing_portal
    resource :checkout, only: :create, controller: "subscription_checkouts" do
      get :success
      get :cancel
    end
  end
  resource :usage, only: :show, controller: "usage"
  post "webhooks/stripe", to: "webhooks/stripe#create", as: :stripe_webhook
  resources :integrations, only: %i[index destroy]
  get "/auth/:strategy/callback", to: "omniauth_callbacks#create", constraints: { strategy: /google_calendar|google_email/ }
  get "/auth/failure", to: "omniauth_callbacks#failure"
  resources :call_reviews, only: %i[index show] do
    resources :call_flags, only: :create
    resource :call_dispute, only: :update
  end

  namespace :staff do
    resources :business_contacts, except: :show
  end

  namespace :admin do
    resources :users, only: %i[index show update destroy] do
      member do
        patch :suspend
        patch :reactivate
      end
    end
  end

  root "users#home"
  get "/updates", to: "user_updates#index", as: :user_updates
  get "/calls/:call_id/live_transcript", to: "live_transcripts#show", as: :live_transcript
  get "up" => "rails/health#show", as: :rails_health_check

  get "/service_finder", to: "service_finder#index"
  post "/service_finder/select", to: "service_finder#select"
  patch "/service_finder/confirm", to: "service_finder#confirm"
  get "/service_finder/cancel", to: "service_finder#cancel"
  patch "/service_finder/cancel", to: "service_finder#cancel"
end
