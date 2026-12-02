# frozen_string_literal: true

module Mood
  # A customer review of a product. Hidden until an admin approves it.
  class Review < ApplicationRecord
    self.table_name = "mood_reviews"

    belongs_to :product, class_name: "Spree::Product", touch: true
    belongs_to :user, class_name: Spree::UserClassHandle.new

    validates :rating, inclusion: { in: 1..5, message: "must be between 1 and 5 stars" }
    validates :title, presence: true, length: { maximum: 100 }
    validates :body, presence: true, length: { in: 10..2000 }
    validates :user_id, uniqueness: { scope: :product_id, message: "has already reviewed this product" }

    before_create :mark_verified_buyer

    scope :approved, -> { where.not(approved_at: nil) }
    scope :pending, -> { where(approved_at: nil) }
    scope :newest_first, -> { order(created_at: :desc) }

    def approved?
      approved_at.present?
    end

    def approve!
      update!(approved_at: Time.current)
    end

    def hide!
      update!(approved_at: nil)
    end

    # First name and last initial, e.g. "Jamie R." Never the email.
    def author_name
      address = user.try(:bill_address) || user.try(:ship_address)
      name = address&.name.to_s.split
      return "Verified customer" if name.empty?

      [ name.first, name.length > 1 ? "#{name.last[0]}." : nil ].compact.join(" ")
    end

    private

    def mark_verified_buyer
      self.verified_buyer = Spree::Order.complete.where(user_id: user_id)
        .joins(line_items: :variant).where(spree_variants: { product_id: product_id }).exists?
    end
  end
end
