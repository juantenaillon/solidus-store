# frozen_string_literal: true

# Rails keeps I18n.locale per server thread. Storefront controllers set it on
# every request, but Active Storage's image/file controllers don't, so an image
# request could inherit whatever locale that thread served last (and fail if
# that locale is no longer available). Serve files in the default locale.
module DefaultLocaleForFiles
  extend ActiveSupport::Concern

  included do
    before_action :use_default_locale
  end

  private

  # A plain reset, like storefront requests do; nothing to restore afterwards.
  def use_default_locale
    I18n.locale = I18n.default_locale
  end
end

Rails.application.config.to_prepare do
  ActiveStorage::BaseController.include(DefaultLocaleForFiles) unless ActiveStorage::BaseController < DefaultLocaleForFiles
end
