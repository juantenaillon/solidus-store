# frozen_string_literal: true

require "solidus_storefront_spec_helper"

# DM Sans is served from this site (shared/_font_preload), not Google Fonts.
RSpec.describe "Fonts" do
  def font_urls(html)
    html.scan(%r{url\("(/assets/dm-sans/[^"]+\.woff2)"\)}).flatten
  end

  it "preloads the self-hosted font on storefront and age-check pages, with no Google Fonts" do
    create(:store)

    [ "/age-check", "/" ].each do |path|
      get path
      expect(response.body).to match(%r{<link rel="preload" href="/assets/dm-sans/dm-sans-latin-\h+\.woff2" as="font" type="font/woff2" crossorigin>})
      expect(font_urls(response.body).size).to eq(2)
      expect(response.body).not_to include("fonts.googleapis.com", "fonts.gstatic.com")
    end
  end

  it "serves both font files" do
    create(:store)
    get "/age-check"

    font_urls(response.body).each do |url|
      get url
      expect(response).to have_http_status(:ok)
      expect(response.body.bytesize).to be > 10_000
    end
  end

  it "ships the font's licence with it" do
    expect(Rails.root.join("app/assets/fonts/dm-sans/OFL.txt").read).to include("SIL OPEN FONT LICENSE Version 1.1")
  end
end
