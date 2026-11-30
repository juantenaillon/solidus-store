# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Checkout date of birth", :age_check, js: true, type: :system do
  include SolidusStorefront::System::CheckoutHelpers

  include_context "checkout setup"

  let(:address) { build(:address, state: state, country: country) }

  before do
    add_mug_to_cart
    checkout_as_guest
    fill_addresses_fields_with(address)
  end

  def add_mug_to_cart
    visit products_path
    click_link mug.name
    click_button "add-to-cart-button"
  end

  it "won't continue without a date of birth" do
    click_button "Save and Continue"
    # The browser refuses to submit an empty required date, so we stay on the address step.
    expect(page).to have_field("order_date_of_birth")
    expect(page).not_to have_current_path("/checkout/delivery")
  end

  it "won't continue for a buyer under 21" do
    fill_in "order_date_of_birth", with: 20.years.ago.to_date
    click_button "Save and Continue"
    # The date field's max is "21 years ago", so the browser won't submit it.
    # The server-side rule is covered in spec/models/mood/order_compliance_spec.rb.
    expect(page).to have_field("order_date_of_birth")
    expect(page).not_to have_current_path("/checkout/delivery")
  end

  it "continues to delivery for a buyer aged 21+" do
    fill_in "order_date_of_birth", with: 30.years.ago.to_date
    click_button "Save and Continue"
    expect(page).to have_current_path("/checkout/delivery")
  end
end
