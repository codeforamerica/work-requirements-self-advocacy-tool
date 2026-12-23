source "https://rubygems.org", cooldown: 3

ruby_version = File.read(File.join(File.dirname(__FILE__), ".ruby-version")).strip
ruby ruby_version

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.7"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 8.0.5"
# Bundle and transpile JavaScript [https://github.com/rails/jsbundling-rails]
gem "jsbundling-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"
gem "aws-sdk-rails", "~> 5"
gem "aws-actionmailer-ses", "~> 1"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[windows jruby]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", ">= 0.1.27", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
# gem "image_processing", "~> 1.2"

gem "activestorage", ">= 8.1.3.1"
gem "browser"
gem "cfa-styleguide", "0.18.0", git: "https://github.com/codeforamerica/honeycrisp-gem"
gem "csv"
gem "dartsass-rails", "~> 0.5.1"
gem "devise", "~> 5.0"
gem "erb", ">= 6.0.5"
gem "grover", ">= 2.0.0"
gem "json", ">= 2.21.2"
gem "mail", ">= 2.9.1"
gem "mixpanel-ruby"
gem "msgpack", ">= 1.8.5"
gem "opentelemetry-exporter-otlp", "~> 0.37"
gem "opentelemetry-instrumentation-all", "~> 0.103"
gem "opentelemetry-resource-detector-aws", "~> 0.7"
gem "opentelemetry-sdk", "~> 1.14"
gem "ostruct"
gem "pg-aws_rds_iam", "~> 0.8"
gem "phonelib"
gem "rails_semantic_logger", "~> 6.0"
gem "request_store", "~> 1.7"
gem "valid_email2"
gem "websocket-driver", ">= 0.9.1"
gem "intercom-rails"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", ">= 1.11.2", platforms: %i[mri windows], require: "debug/prelude"

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false

  gem "dotenv"
  gem "i18n-tasks", "~> 1.2.1"

  gem "factory_bot_rails"
  gem "rails-controller-testing"
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
  gem "standard", ">= 1.35.1"
  gem "pry", "~> 0.16.1"
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "selenium-webdriver"
  gem "rspec-rails"
end

gem "aws-sdk-core", ">= 3.263.0"
gem "crass", ">= 1.0.9"
gem "jwt", ">= 3.3.1"

gem "action_text-trix", ">= 2.1.20"
