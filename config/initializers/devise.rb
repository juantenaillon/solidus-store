# frozen_string_literal: true

Devise.secret_key = 'e13bbbda20c63b70f8352bb7a8e85556770a2ee76c21aa647b164529c8211e2353a797b20971e758007087e054ce71e1d8b6e5ef8594889dec5f256133a47a20'
Devise.email_regexp = Spree::Config.default_email_regexp
Devise.setup do |config|
  config.parent_controller = 'StoreDeviseController'
  config.mailer = 'UserMailer'
end
