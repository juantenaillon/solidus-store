# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Admin navigation and promotions", type: :request do
  before do
    create(:store)
    sign_in(create(:admin_user))
  end

  it "lists promotions instead of failing (solidus_admin pagination bridge)" do
    create(:promotion, :with_order_adjustment, name: "Black Friday 20%")
    get "/admin/promotions"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Black Friday 20%")
  end

  it "pages through promotions" do
    create_list(:promotion, 21, :with_order_adjustment)
    get "/admin/promotions", params: { page: 2 }
    expect(response).to have_http_status(:ok)
  end

  it "links Reviews, Subscriptions and Import products from the admin menu" do
    get "/admin/promotions"

    expect(response.body).to include('href="/admin/reviews"')
    expect(response.body).to include('href="/admin/subscriptions"')
    expect(response.body).to include('href="/admin/catalog_imports"')
    expect(response.body).to include("Import products")
  end

  it "keeps the legacy promotion pages working" do
    get "/admin/promotions", params: { solidus_admin: "false" }
    expect(response).to have_http_status(:ok)
    get "/admin/promotion_categories"
    expect(response).to have_http_status(:ok)
  end
end
