# frozen_string_literal: true

# Devise falls back to Rails.application.secret_key_base (stored in encrypted
# credentials / SECRET_KEY_BASE env var). Never hardcode a key here.
Devise.email_regexp = Spree::Config.default_email_regexp
Devise.setup do |config|
  config.parent_controller = "StoreDeviseController"
  config.mailer = "UserMailer"
end
