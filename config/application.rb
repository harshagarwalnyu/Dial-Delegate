require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module DialDelegate
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets middleware tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # Call times and scheduling slots are shown in New York time.
    config.time_zone = "America/New_York"
    # config.eager_load_paths << Rails.root.join("extras")

    # Seconds between lines of a simulated call, so a live transcript can be followed.
    config.x.call_line_delay = ENV.fetch("CALL_LINE_DELAY", Rails.env.test? ? 0 : 1.5).to_f

    # Active Record encryption keys for local runs and CI only. They are not secret;
    # production must load its own keys (generate them with bin/rails db:encryption:init).
    unless Rails.env.production?
      config.active_record.encryption.primary_key = "local-only-primary-key-not-secret"
      config.active_record.encryption.deterministic_key = "local-only-deterministic-key-not-secret"
      config.active_record.encryption.key_derivation_salt = "local-only-key-derivation-salt-not-secret"
    end
  end
end
