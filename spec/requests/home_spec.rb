# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Home layout", type: :request do
  before { create(:store) }

  it "renders the shop by need homepage, even without Mood's taxonomies" do
    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Weed for every need.")
    expect(response).to render_template(layout: "layouts/storefront")
  end
end
