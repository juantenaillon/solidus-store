# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::Review do
  let(:product) { create(:product) }
  let(:user) { create(:user) }

  def review(**attrs)
    described_class.new({ product: product, user: user, rating: 5, title: "Great", body: "Helped me sleep well." }.merge(attrs))
  end

  it "needs 1-5 stars, a headline and at least 10 characters" do
    expect(review(rating: 0)).not_to be_valid
    expect(review(rating: 6)).not_to be_valid
    expect(review(title: "")).not_to be_valid
    expect(review(body: "short")).not_to be_valid
    expect(review).to be_valid
  end

  it "allows one review per customer per product" do
    review.save!
    expect(review).not_to be_valid
  end

  it "starts hidden until approved, and can be hidden again" do
    r = review
    r.save!
    expect(described_class.approved).to be_empty

    r.approve!
    expect(described_class.approved).to eq([ r ])
    r.hide!
    expect(described_class.approved).to be_empty
  end

  it "marks customers who bought the product as verified buyers" do
    order = create(:completed_order_with_totals, user: user)
    bought = order.line_items.first.product
    expect(review(product: bought).tap(&:save!).verified_buyer).to be(true)
    expect(review.tap(&:save!).verified_buyer).to be(false)
  end
end

RSpec.describe Mood::ProductRating do
  let(:product) { create(:product) }

  def approved_review(stars)
    Mood::Review.create!(product: product, user: create(:user), rating: stars, title: "t",
                         body: "A long enough review.", approved_at: Time.current)
  end

  it "combines the imported rating with approved site reviews, weighted by count" do
    product.set_property("Rating", "4.6 (1507 reviews)")
    approved_review(1)
    Mood::Review.create!(product: product, user: create(:user), rating: 1, title: "t", body: "Pending one here.")

    rating = described_class.new(product)
    expect(rating.count).to eq(1508)
    expect(rating.average).to eq(((4.6 * 1507 + 1) / 1508).round(1))
  end

  it "uses only site reviews when nothing was imported" do
    approved_review(5)
    approved_review(4)
    expect(described_class.new(product)).to have_attributes(count: 2, average: 4.5)
  end

  it "has no rating without reviews" do
    expect(described_class.new(product).any?).to be(false)
  end
end
