# frozen_string_literal: true

# Storefront visitors must confirm they are 21 or older. The answer is kept for
# 30 days in a signed cookie (it can't be forged by editing the cookie).
# Admin pages are not affected.
#
# Two ways of asking:
# - Browsing pages (home, product listings and pages, categories, the quiz)
#   render in full with an age overlay on top until the visitor confirms, as on
#   mood.com. Search engines and AI agents can then read the catalog; people
#   can't use the page until they answer. Declared with `age_gate_overlay`.
# - Everything else (cart, checkout, sign-in, account) redirects to the
#   age-check page and can't be used at all without the cookie. Checkout also
#   asks for a date of birth.
module AgeGate
  extend ActiveSupport::Concern

  COOKIE = :age_verified
  VERIFIED = "21+"
  REMEMBER_FOR = 30.days

  included do
    class_attribute :age_gate_overlay_actions, default: []
    before_action :require_age_verification
    helper_method :age_gate_overlay?
  end

  class_methods do
    def age_gate_overlay(*actions)
      self.age_gate_overlay_actions = actions.map(&:to_s)
    end
  end

  def self.enabled?
    Rails.configuration.x.age_gate_enabled != false
  end

  private

  def age_gate_overlay?
    @age_gate_overlay == true
  end

  def require_age_verification
    return unless AgeGate.enabled?
    return if request.path.start_with?("/admin") # staff sign-in shares the storefront's Devise controller
    return if cookies.signed[COOKIE] == VERIFIED

    return_to = request.get? || request.head? ? request.fullpath : nil
    if return_to && age_gate_overlay_actions.include?(action_name) && (request.format.html? || request.format.to_s == "*/*")
      @age_gate_overlay = true
      @age_gate_return_to = return_to
    else
      redirect_to main_app.age_check_path(return_to: return_to)
    end
  end
end
