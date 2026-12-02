# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Product page", type: :system do
  let(:count) { create(:option_type, name: "count", presentation: "Count") }
  let(:one) { create(:option_value, option_type: count, name: "1", presentation: "1") }
  let(:five) { create(:option_value, option_type: count, name: "5", presentation: "5") }
  let(:product) { create(:product, name: "Cereal Milk", price: 16, option_types: [ count ]) }

  before do
    create(:store)
    create(:variant, product: product, price: 16, option_values: [ one ])
    create(:variant, product: product, price: 64, option_values: [ five ])
    3.times { create(:image, viewable: product.master) }
  end

  it "shows each amount as a button with its price per unit in italics" do
    visit product_path(product)

    buttons = all(".selection-items").map { |b| b.text.squish }
    expect(buttons).to eq([ "1 ct $16.00/ct", "5 ct $12.80/ct" ])
    expect(page).to have_css(".selection-items em.italic", text: "$12.80/ct")
  end

  it "shows every image in a carousel with thumbnails" do
    visit product_path(product)

    expect(page).to have_css("[data-carousel-target=slide]", count: 3)
    expect(page).to have_css("[data-carousel-target=thumb]", count: 3)
  end

  context "with JavaScript", :subscriptions, js: true do
    # The stepper and carousel buttons are named by aria-label (they show only - + and arrows).
    around do |example|
      previous = Capybara.enable_aria_label
      Capybara.enable_aria_label = true
      example.run
    ensure
      Capybara.enable_aria_label = previous
    end

    it "steps the quantity with - and +, never below 1, and adds that many to the cart" do
      visit product_path(product)

      expect(page).to have_button("Decrease quantity", disabled: true)
      2.times { click_button "Increase quantity" }
      expect(page).to have_field("quantity", with: "3")
      click_button "Decrease quantity"
      expect(page).to have_field("quantity", with: "2")

      find(".selection-items", text: "5 ct").click
      expect(page).to have_css("#cta_price", text: "$96.00") # 2 x $64, 25% off (subscribe is the default)
      choose "purchase_type_one_time"
      expect(page).to have_css("#cta_price", text: "$128.00") # 2 x $64

      click_button "add-to-cart-button"
      expect(page).to have_content("Shopping Cart")
      expect(page).to have_field("order_line_items_attributes_0_quantity", with: "2")
    end

    it "moves through the images with the arrows" do
      visit product_path(product)

      expect(page).to have_css("[data-carousel-target=status]", text: "1 / 3")
      click_button "Next image"
      expect(page).to have_css("[data-carousel-target=status]", text: "2 / 3")
      find("[data-carousel-target=thumb][data-index='2']").click
      expect(page).to have_css("[data-carousel-target=status]", text: "3 / 3")
      expect(page).to have_button("Next image", disabled: true)
    end
  end
end
