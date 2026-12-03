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

  # Publications that covered Mood, as on mood.com: [file, name, height classes].
  # Heights differ per logo so they look the same size side by side.
  PRESS_LOGOS = [
    [ "forbes", "Forbes", "h-[12px] sm:h-[14px] lg:h-[26px]" ],
    [ "vice", "VICE", "h-[12px] sm:h-[13px] lg:h-[26px]" ],
    [ "inc", "Inc.", "h-[12px] sm:h-[14px] lg:h-[27px]" ],
    [ "benzinga", "Benzinga", "h-[10px] sm:h-[11px] lg:h-[20px]" ],
    [ "huffpost", "HuffPost", "h-[10px] sm:h-[12px] lg:h-[21px]" ]
  ].freeze

  # Inline SVG (so it takes the text colour), labelled with the publication name.
  # Only reads our own files from app/assets/images/press.
  def press_logo(file, name, classes)
    svg = Rails.root.join("app/assets/images/press/#{file}.svg").read
    svg.sub("<svg", %(<svg role="img" aria-label="#{ERB::Util.html_escape(name)}" class="#{classes} w-auto")).html_safe # rubocop:disable Rails/OutputSafety
  end
end
