require 'sidekiq/web'
require 'sidekiq/cron/web'

Rails.application.routes.draw do

  devise_for :users, controllers: {
    registrations: 'users/registrations',
    omniauth_callbacks: 'users/omniauth_callbacks'
  }

  root 'home#index'
  get '/about', to: 'home#about', as: 'about'
  get '/donate', to: 'home#donate', as: 'donate'
  get '/terms', to: 'home#licence', as: 'terms'
  get '/citation', to: 'home#citation', as: 'citation'
  get '/profile', to: 'profile#index', as: 'profile'
  resource :terms_acceptance, only: %i[new create]

  namespace 'api' do
    namespace 'v1' do
      get '/', to: 'home#index'
      get '/me', to: 'users#me'
      # Public history of the dataset versions (DatasetVersion), no token needed
      get '/changelog', to: 'changelog#index'
      # The OpenAPI description of this API, no token needed (Openapi::Document)
      get '/openapi.:format', to: 'openapi#show', constraints: { format: /json|yaml/ }

      resources :kingdoms, only: %i[index show]
      resources :subkingdoms, only: %i[index show]
      resources :division_orders, only: %i[index show]
      resources :division_classes, only: %i[index show]
      resources :divisions, only: %i[index show]
      resources :families, only: %i[index show] do
        resources :genus, only: %i[index show]
      end
      resources :genus, only: %i[index show] do
        resources :plants, only: %i[index show]
        resources :species, only: %i[index show]
      end

      resources :plants, only: %i[index show] do
        resources :species, only: %i[index show]
        post '/report', action: :report, on: :member
        get '/search', action: :search, on: :collection
      end

      resources :species, only: %i[index show] do
        resources :record_corrections, only: %i[index], path: 'corrections'
        resources :synonyms, only: %i[index]
        post '/report', action: :report, on: :member
        get '/facts', action: :facts, on: :member
        get '/search', action: :search, on: :collection
      end

      resources :record_corrections, path: 'corrections', only: %i[index show] do
        # PATCH only: `resources ... only: :update` would also open PUT.
        patch '/', action: :update, on: :member
        # Declared before the two-segment create route below, which would
        # otherwise read /corrections/12/accept as a record type and an id.
        post :accept, on: :member
        post :reject, on: :member
        post '/:record_type/:record_id', to: 'record_corrections#create', on: :collection
        get :mine, to: 'record_corrections#index', on: :collection, mine: true
      end

      resources :zones, path: 'distributions', only: %i[index show] do
        resources :plants, only: %i[index show]
        resources :species, only: %i[index show]
      end
    end

    namespace 'auth' do
      post '/claim', to: 'auth#claim'
    end

    match '*all', controller: 'api', action: 'cors_preflight_check', via: [:options]
  end

  namespace 'explore' do
    get '/', to: 'species#index'
    # The dump page offered a 2020 snapshot as if it were current; old links land on the database overview.
    get '/data', to: redirect('/#data')
    resources :species, only: %i[index show] do
      resources :record_corrections, only: %i[index], path: 'corrections'
      get :sources, on: :member
    end
    resources :genus, only: %i[index show] do
    end
    resources :record_corrections, path: 'corrections', only: %i[index show] do

    end
  end

  namespace 'management' do
    authenticate :user, ->(user) { user.admin? } do
      mount PgHero::Engine, at: 'pghero'
      mount Sidekiq::Web => '/sidekiq'
    end

    get '/', to: 'plants#index'
    get '/data_quality', to: 'data_quality#index'
    resources :data_runs, only: %i[index show]
    resources :species_facts, only: %i[index]

    resources :users
    resources :user_queries, only: %i[index] do
      get :stats, on: :collection
    end
    resources :subkingdoms
    resources :species_images do
      get :chaos, on: :collection
      patch :as_main_image, on: :member
    end
    resources :record_corrections, only: %i[index destroy] do
      patch :bulk, on: :collection
      patch :accept, on: :member
      patch :reject, on: :member
    end

    resources :species do
      resources :species_images do
        get :chaos, on: :collection
      end
      patch :refresh, on: :member
    end

    resources :plants
    resources :major_groups
    resources :kingdoms
    resources :genuses
    resources :foreign_sources_plants
    resources :foreign_sources
    resources :families
    resources :divisions
    resources :division_orders
    resources :division_classes
  end

end
