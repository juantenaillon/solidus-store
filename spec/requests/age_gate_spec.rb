# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "21+ age gate", :age_gate, type: :request do
  before { create(:store) }

  it "sends first-time visitors to the age check, remembering where they were going" do
    get "/products?keywords=gummies"

    expect(response).to redirect_to("/age-check?return_to=%2Fproducts%3Fkeywords%3Dgummies")
  end

  it "lets visitors in after they confirm they are 21+, and remembers it" do
    post "/age-check", params: { return_to: "/products" }
    expect(response).to redirect_to("/products")

    get "/products"
    expect(response).to have_http_status(:ok)
    get "/"
    expect(response).to have_http_status(:ok)
  end

  it "shows an exit page to visitors under 21 and keeps the store closed" do
    get "/age-check/denied"
    expect(response.body).to include("Sorry, you need to be 21 or older")

    get "/"
    expect(response).to redirect_to(%r{/age-check})
  end

  it "also covers sign-in and cart pages" do
    get "/login"
    expect(response).to redirect_to(%r{/age-check})
    get "/cart"
    expect(response).to redirect_to(%r{/age-check})
  end

  it "never redirects to another site after confirming" do
    post "/age-check", params: { return_to: "//evil.example.com/phish" }
    expect(response).to redirect_to("/")

    post "/age-check", params: { return_to: "https://evil.example.com" }
    expect(response).to redirect_to("/")
  end

  it "does not trust a hand-made cookie" do
    cookies[:age_verified] = "21+"
    get "/"
    expect(response).to redirect_to(%r{/age-check})
  end

  it "does not gate the admin or the health check" do
    get "/up"
    expect(response).to have_http_status(:ok)

    get "/admin/login"
    expect(response).not_to redirect_to(%r{/age-check})
  end
end
