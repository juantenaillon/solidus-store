# frozen_string_literal: true

# The 21+ age gate shown before the storefront.
class AgeChecksController < ApplicationController
  include Spree::Core::ControllerHelpers::Store

  layout "age_gate"

  def show
    @return_to = safe_return_path
  end

  def create
    cookies.signed[AgeGate::COOKIE] = {
      value: AgeGate::VERIFIED, expires: AgeGate::REMEMBER_FOR, httponly: true, same_site: :lax
    }
    redirect_to safe_return_path || root_path
  end

  def denied
  end

  private

  # Only same-site paths, so the gate can't be used to redirect elsewhere.
  def safe_return_path
    path = params[:return_to].to_s
    path if path.start_with?("/") && !path.start_with?("//") && !path.start_with?("/age-check")
  end
end
