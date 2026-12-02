# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Product reviews", type: :system do
  let(:product) { create(:product, name: "Sleep Gummies") }

  before do
    create(:store)
    product.set_property("Rating", "4.6 (1507 reviews)")
  end

  it "shows the star rating and review count under the product name, linking to the reviews" do
    visit product_path(product)

    within("#rating-summary") do
      expect(page).to have_content("4.6")
      expect(page).to have_content("1,507 reviews")
    end
    expect(find("#rating-summary")[:href]).to eq("#reviews")
    within("#reviews") do
      expect(page).to have_content("Based on 1,507 reviews")
      expect(page).to have_content("Includes 1,507 reviews from mood.com.")
      expect(page).to have_link("Write a review")
      expect(page).not_to have_css("#new-review")
    end
  end

  it "sends signed-out visitors to sign in, then straight back to the open review form" do
    user = create(:user, password: "secret123")
    visit product_path(product)
    click_link "Write a review"

    expect(page).to have_current_path(login_path)
    expect(page).to have_content("Sign in to write a review")
    fill_in "spree_user_email", with: user.email
    fill_in "spree_user_password", with: "secret123"
    click_button "Login"

    expect(page).to have_current_path(product_path(product, review: 1))
    expect(page).to have_css("details[open] #new-review")
  end

  it "lets a signed-in customer write a review, shown once approved" do
    user = create(:user, password: "secret123")
    visit login_path
    fill_in "spree_user_email", with: user.email
    fill_in "spree_user_password", with: "secret123"
    click_button "Login"

    visit product_path(product)
    find("#write-review summary", text: "Write a review").click
    within("#new-review") do
      choose "review_rating_5"
      fill_in "Headline", with: "Best sleep in years"
      fill_in "Your review", with: "Two gummies and I was out by ten."
      click_button "Submit review"
    end
    expect(page).to have_content("It will appear once it's been approved")
    expect(page).not_to have_content("Two gummies and I was out by ten.")

    Mood::Review.last.approve!
    visit product_path(product)
    expect(page).to have_content("Two gummies and I was out by ten.")
    within("#rating-summary") { expect(page).to have_content("1,508 reviews") }
  end

  it "doesn't offer a second review to a customer who already reviewed" do
    user = create(:user, password: "secret123")
    review = Mood::Review.create!(product: product, user: user, rating: 4, title: "Good", body: "Worked well for me.")
    visit login_path
    fill_in "spree_user_email", with: user.email
    fill_in "spree_user_password", with: "secret123"
    click_button "Login"

    visit product_path(product)
    expect(page).to have_css("#own-review-status", text: "once it's been approved")
    expect(page).not_to have_css("#new-review")

    review.approve!
    visit product_path(product)
    expect(page).to have_css("#own-review-status", text: "You reviewed this product on")
  end
end
