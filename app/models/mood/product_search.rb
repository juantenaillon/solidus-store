# frozen_string_literal: true

module Mood
  # Solidus product search that also hides products that can't be sold in the
  # visitor's "Deliver to" state.
  class ProductSearch < Spree::Core::Search::Base
    protected

    def get_base_scope
      StateAvailability.filter(super, @properties[:ship_state])
    end

    def prepare(params)
      super
      @properties[:ship_state] = params[:ship_state]
    end
  end
end
