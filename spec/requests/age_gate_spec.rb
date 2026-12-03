# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "21+ age gate", :age_gate, type: :request do
  before { create(:store) }

  it "shows browsing pages under an age overlay, so search engines can read them" do
    product = create(:product, name: "Sleepy Gummies")
    [ "/", "/products?keywords=gummies", "/products/#{product.slug}", "/quiz" ].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      overlay = Nokogiri::HTML(response.body).at_css("[data-age-gate-overlay]")
      expect(overlay).to be_present, "no overlay on #{path}"
      expect(overlay["role"]).to eq("dialog")
      expect(overlay.at_css("input[name=return_to]")["value"]).to eq(path)
      expect(response.body).to match(/<div class="min-h-screen[^>]*\binert\b/)
    end
    get "/products/#{product.slug}", headers: { "Accept" => "*/*" } # e.g. curl and some AI agents
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Sleepy Gummies")
  end

  it "still loads the header's cart icon under the overlay" do
    get "/cart_link"
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Are you 21 or older?")
  end

  it "keeps the age check page itself out of search results" do
    get "/age-check"
    expect(response.body).to include('<meta name="robots" content="noindex">')
    expect(Nokogiri::HTML(response.body).at_css("h1").text).to eq("Are you 21 or older?")
  end

  it "redirects non-page requests on browsing routes instead of showing the overlay" do
    get "/products", headers: { "Accept" => "application/json" }
    expect(response).to redirect_to(%r{/age-check})
  end

  it "lets visitors in after they confirm they are 21+, and remembers it" do
    post "/age-check", params: { return_to: "/products" }
    expect(response).to redirect_to("/products")

    get "/products"
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("data-age-gate-overlay")
    expect(response.body).not_to include("inert")
    get "/"
    expect(response).to have_http_status(:ok)
  end

  it "shows an exit page to visitors under 21 and keeps the store closed" do
    get "/age-check/denied"
    expect(response.body).to include("Sorry, you need to be 21 or older")

    get "/"
    expect(response.body).to include("data-age-gate-overlay")
  end

  it "redirects sign-in, cart and checkout instead of overlaying them" do
    get "/checkout"
    expect(response).to redirect_to(%r{/age-check})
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
    expect(response.body).to include("data-age-gate-overlay")
    get "/cart"
    expect(response).to redirect_to(%r{/age-check})
  end

  it "does not gate the admin or the health check" do
    get "/up"
    expect(response).to have_http_status(:ok)

    get "/admin/login"
    expect(response).not_to redirect_to(%r{/age-check})
  end
end
