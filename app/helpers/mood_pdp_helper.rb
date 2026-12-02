# frozen_string_literal: true

# Price-per-unit for "amount" options on the product page, e.g. "$3.20/ct".
module MoodPdpHelper
  AMOUNT_UNITS = { "count" => "ct", "grams" => "g", "oz" => "oz" }.freeze

  def amount_unit(option_type)
    AMOUNT_UNITS[option_type.name.to_s.downcase]
  end

  # "5" => 5, "3.5" => 3.5, "2 x 10ct" => 20, "2 x 3.5g" => 7; nil when unreadable.
  def amount_quantity(presentation)
    text = presentation.to_s.downcase
    if (pack = text.match(/(\d+(?:\.\d+)?)\s*x\s*(\d+(?:\.\d+)?)/))
      pack[1].to_f * pack[2].to_f
    elsif (number = text.match(/\A\s*(\d+(?:\.\d+)?)/))
      number[1].to_f
    end
  end

  # "$3.20/ct" for a variant, from its amount option; nil if it has none.
  def unit_price_label(variant, pricing_options = current_pricing_options)
    price = variant.price_for_options(pricing_options)&.money
    return unless price

    variant.option_values.each do |value|
      unit = amount_unit(value.option_type)
      quantity = amount_quantity(value.presentation)
      next unless unit && quantity&.positive?

      per_unit = Spree::Money.new(price.to_d / quantity, currency: price.currency)
      return "#{per_unit}/#{unit}"
    end
    nil
  end

  # The variant that has this option value and the first value of every other
  # option type, used to price each button before the visitor picks anything.
  def variant_for_option_value(product, option_value)
    product.variants.find { |variant| variant.option_value_ids.include?(option_value.id) }
  end
end
