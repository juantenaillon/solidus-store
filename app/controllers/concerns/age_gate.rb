# frozen_string_literal: true

# Storefront visitors must confirm they are 21 or older before seeing any page.
# The answer is kept for 30 days in a signed cookie (it can't be forged by
# editing the cookie). Checked on the server, so disabling JavaScript doesn't
# bypass it. Admin pages are not affected.
module AgeGate
  extend ActiveSupport::Concern

  COOKIE = :age_verified
  VERIFIED = "21+"
  REMEMBER_FOR = 30.days

  included do
    before_action :require_age_verification
  end

  def self.enabled?
    Rails.configuration.x.age_gate_enabled != false
  end

  private

  def require_age_verification
    return unless AgeGate.enabled?
    return if request.path.start_with?("/admin") # staff sign-in shares the storefront's Devise controller
    return if cookies.signed[COOKIE] == VERIFIED

    return_to = request.get? || request.head? ? request.fullpath : nil
    redirect_to main_app.age_check_path(return_to: return_to)
  end
end
