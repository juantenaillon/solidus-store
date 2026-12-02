# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Subscribe & save checkout", :subscriptions, js: true, type: :system do
  include SolidusStorefront::System::CheckoutHelpers

  include_context "checkout setup"

  let(:user) { create(:user, password: "secret123") }

  before do
    mug.update!(price: 20)
    visit login_path
    fill_in "spree_user_email", with: user.email
    fill_in "spree_user_password", with: "secret123"
    click_button "Login"
  end

  it "defaults to subscribe every 4 weeks, discounts 25%, and needs consent to renew" do
    visit product_path(mug)
    expect(page).to have_checked_field("purchase_type_subscription")
    expect(page).to have_select("subscription_interval_weeks", selected: "Every 4 weeks")
    expect(page).to have_css("#cta_price", text: "$15.00")

    select "Every 8 weeks", from: "subscription_interval_weeks"
    click_button "add-to-cart-button"
    within("[data-subscription-note]") do
      expect(page).to have_content("Every 8 weeks")
      expect(page).to have_content("25% off")
    end

    click_button "Checkout"
    fill_addresses_fields_with(build(:address, state: state, country: country))
    click_button "Save and Continue"
    click_button "Save and Continue" # delivery
    choose "Check" if page.has_field?("Check", wait: 1)
    click_button "Save and Continue" # payment

    expect(page).to have_css("#auto-renewal-terms", text: "every 8 weeks")
    check "Agree to Terms of Service"
    click_button "Place Order"
    expect(page).to have_current_path(%r{/checkout/confirm}) # browser blocks: consent box is required

    check "accept_auto_renewal"
    click_button "Place Order"
    expect(page).to have_content("Your order has been processed successfully")

    subscription = Mood::Subscription.last
    expect(subscription).to have_attributes(user: user, variant: mug.master, interval_weeks: 8)
    expect(Spree::Order.complete.last.auto_renew_consented_at).to be_present

    visit account_subscriptions_path
    expect(page).to have_content(mug.name)
    expect(page).to have_content("Next order")
  end
end
