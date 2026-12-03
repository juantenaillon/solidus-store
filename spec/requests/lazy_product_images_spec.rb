# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Product image URLs", type: :request do
  let(:product) { create(:product_in_stock, name: "Sleep Gummies") }
  let!(:image) { create(:image, viewable: product.master) }

  before { create(:store) }

  it "renders pages without resizing any image" do
    expect { get products_path }.not_to change(ActiveStorage::VariantRecord, :count)

    expect(response.body).to include("/rails/active_storage/representations/")
  end

  it "resizes an image when the browser requests it, as a long-cached WebP in one request" do
    url = image.url(:small)
    expect(url).to start_with("/rails/active_storage/representations/proxy/")

    expect { get url }.to change(ActiveStorage::VariantRecord, :count).by(1)
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/webp")
    expect(response.headers["Cache-Control"]).to include("public", "max-age=")
  end

  it "serves images even if the server thread was left in a locale that no longer exists" do
    url = image.url(:small)
    I18n.available_locales = [ :en, :fr ]
    I18n.locale = :fr # what a previous request on this thread could leave behind
    I18n.available_locales = [ :en ]

    get url
    expect(response).to have_http_status(:ok)
  ensure
    I18n.available_locales = [ :en ]
    I18n.locale = :en
  end

  it "still returns a URL for every product image style" do
    Spree::Config.product_image_styles.each_key do |style|
      expect(image.url(style)).to start_with("/rails/active_storage/representations/proxy/")
    end
  end
end
