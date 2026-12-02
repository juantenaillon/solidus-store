# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Reviews", type: :request do
  let(:product) { create(:product, name: "Sleep Gummies") }
  let(:params) { { review: { rating: 4, title: "Solid", body: "Fell asleep in 30 minutes." } } }

  before { create(:store) }

  it "asks visitors to sign in before reviewing" do
    expect { post product_reviews_path(product), params: params }.not_to change(Mood::Review, :count)
    expect(response).to redirect_to(login_path)
  end

  context "signed in" do
    let(:user) { create(:user) }

    before { sign_in(user) }

    it "saves the review for approval without showing it yet" do
      expect { post product_reviews_path(product), params: params }.to change(Mood::Review.pending, :count).by(1)
      follow_redirect!
      expect(response.body).to include("It will appear once it&#39;s been approved")
      expect(response.body).not_to include("Fell asleep in 30 minutes.")
    end

    it "shows an approved review on the product page" do
      post product_reviews_path(product), params: params
      Mood::Review.last.approve!

      get product_path(product)
      expect(response.body).to include("Fell asleep in 30 minutes.")
      expect(response.body).to include("4.0").and include("1 review")
    end

    it "refuses a second review of the same product" do
      post product_reviews_path(product), params: params
      expect { post product_reviews_path(product), params: params }.not_to change(Mood::Review, :count)
      follow_redirect!
      expect(response.body).to include("has already reviewed this product")
    end

    it "explains what is wrong with an invalid review" do
      post product_reviews_path(product), params: { review: { rating: 4, title: "", body: "short" } }
      follow_redirect!
      expect(response.body).to include("Title can&#39;t be blank")
    end
  end

  describe "admin moderation" do
    let!(:review) do
      Mood::Review.create!(product: product, user: create(:user), rating: 2, title: "Meh", body: "Did nothing for me.")
    end

    it "lets admins approve, hide and delete reviews" do
      sign_in(create(:admin_user))

      get admin_reviews_path
      expect(response.body).to include("Did nothing for me.")

      patch approve_admin_review_path(review)
      expect(review.reload).to be_approved
      patch hide_admin_review_path(review)
      expect(review.reload).not_to be_approved
      expect { delete admin_review_path(review) }.to change(Mood::Review, :count).by(-1)
    end

    it "keeps customers out" do
      sign_in(create(:user))

      patch approve_admin_review_path(review)
      expect(review.reload).not_to be_approved
    end
  end
end
