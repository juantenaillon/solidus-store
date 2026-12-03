# frozen_string_literal: true

class ProductCardComponent < ViewComponent::Base
  def initialize(
    product,
    locale: I18n.locale,
    price: product.master.default_price,
    additional_classes: "",
    home_collection: false,
    note: nil,
    priority: false
  )
    @product = product
    @locale = locale
    @price = price
    @additional_classes = additional_classes
    @home_collection = home_collection
    @note = note
    @priority = priority
  end

  # Card images are 400px squares ("small" style). Only cards in the first
  # screenful load right away (priority: true); the rest load as they scroll in.
  IMAGE_SIZE = 400

  def image_loading_options
    { width: IMAGE_SIZE, height: IMAGE_SIZE, decoding: "async",
      loading: @priority ? "eager" : "lazy", fetchpriority: ("high" if @priority) }.compact
  end

  # note: an optional line above the name, e.g. why the quiz picked it.
  attr_reader :product, :locale, :price, :additional_classes, :note

  def main_image
    product.gallery.images.first
  end

  def display_price
    @display_price ||= price&.money
  end

  # Moods, potency and rating shown on the card.
  def facts
    @facts ||= Mood::CardFacts.new(product)
  end

  def rating
    facts.rating
  end

  # 1507 => "1.5k", 980 => "980".
  def short_count(count)
    count >= 1000 ? "#{(count / 1000.0).round(1).to_s.delete_suffix('.0')}k" : count.to_s
  end
end
