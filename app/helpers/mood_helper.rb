# frozen_string_literal: true

module MoodHelper
  # List-valued copy (bullets, stats). Falls back to English when the current
  # locale has no translation, instead of rendering a "translation missing" span.
  def mood_list(key)
    Array(I18n.t(key, default: nil).presence || I18n.t(key, locale: :en))
  end

  # Where a homepage / header category tile links: its taxon page, or the
  # product type page when the tile covers several categories (e.g. Treats).
  def storefront_tile_path(tile)
    tile.type_slug ? products_path(type: tile.type_slug) : nested_taxons_path(tile.taxon.permalink)
  end
end
