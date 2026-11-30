# frozen_string_literal: true

class ShipStatesController < StoreController
  def update
    abbr = params[:state].to_s.upcase
    if Mood::StateAvailability.us_states.exists?(abbr: abbr)
      cookies.permanent[ShipStateSelection::COOKIE] = { value: abbr, same_site: :lax }
    else
      cookies.delete(ShipStateSelection::COOKIE)
    end
    redirect_back_or_to root_path
  end
end
