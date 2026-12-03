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

  # Card images are squares shown ~130-190px wide: the browser picks the 280px
  # "card" or the 400px "small" style for its screen. Only cards in the first
  # screenful load right away (priority: true); the rest load as they scroll in.
  IMAGE_SIZE = 400
  IMAGE_SIZES = "(min-width: 768px) 190px, 140px"

  def image_loading_options
    { width: IMAGE_SIZE, height: IMAGE_SIZE, decoding: "async",
      srcset: ("#{main_image.url(:card)} 280w, #{main_image.url(:small)} 400w" if main_image),
      sizes: (IMAGE_SIZES if main_image),
      loading: @priority ? "eager" : "lazy", fetchpriority: ("high" if @priority) }.compact
  end

  # note: an optional line above the name, e.g. why the quiz picked it.
  attr_reader :product, :locale, :price, :additional_classes, :note

  def main_image
    return @main_image if defined?(@main_image)

    @main_image = product.gallery.images.first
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
