# frozen_string_literal: true

module MoodHelper
  # List-valued copy (bullets, stats). Falls back to English when the current
  # locale has no translation, instead of rendering a "translation missing" span.
  def mood_list(key)
    Array(I18n.t(key, default: nil).presence || I18n.t(key, locale: :en))
  end
end
