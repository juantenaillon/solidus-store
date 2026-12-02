# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Deliver-to state", type: :system do
  let!(:texas) { create(:state, name: "Texas", state_code: "TX") }
  let!(:florida) { create(:state, name: "Florida", state_code: "FL", country: texas.country) }
  let!(:gummies) { create(:product_in_stock, name: "THC Gummies") }
  let!(:cap) { create(:product_in_stock, name: "Mood Cap") }

  before do
    create(:store)
    gummies.set_property("Allowed states", "FL, NY")
  end

  it "shows every product until a state is chosen" do
    visit products_path
    expect(page).to have_content("THC Gummies")
    expect(page).to have_content("Mood Cap")
  end

  it "hides products that can't ship to the chosen state, everywhere they're listed" do
    visit products_path
    select "Texas", from: "ship_state_select"
    within("form:has(#ship_state_select)") { click_button "Set delivery state" }

    visit products_path
    expect(page).to have_content("Mood Cap")
    expect(page).not_to have_content("THC Gummies")

    visit products_path(keywords: "gummies")
    expect(page).not_to have_content("THC Gummies")

    select "Florida", from: "ship_state_select"
    within("form:has(#ship_state_select)") { click_button "Set delivery state" }
    visit products_path
    expect(page).to have_content("THC Gummies")
  end

  it "explains on the product page and removes Add To Cart" do
    visit products_path
    select "Texas", from: "ship_state_select"
    within("form:has(#ship_state_select)") { click_button "Set delivery state" }

    visit product_path(gummies)
    expect(page).to have_css("#not-available-in-state", text: "Not available in Texas")
    expect(page).not_to have_button("add-to-cart-button")
  end

  it "clears the choice when an unknown state is sent" do
    visit products_path
    select "Texas", from: "ship_state_select"
    within("form:has(#ship_state_select)") { click_button "Set delivery state" }

    page.driver.submit :patch, ship_state_path, { state: "ZZ" }
    visit products_path
    expect(page).to have_content("THC Gummies")
    expect(find("#ship_state_select").value).to eq("") # no state chosen
  end
end
