# frozen_string_literal: true

# Solidus builds a product image URL by resizing the image right there, while
# the page renders (Spree::ActiveStorageAdapter::Attachment#url calls
# `variant(...).processed`). A page showing ~20 product images then resizes all
# of them inside one request, which runs a 512 MB server out of memory.
#
# Return Active Storage's lazy representation URL instead: the page renders
# without touching any image, and each image is resized (once, then reused)
# when the browser requests it, spread across normal requests.
#
# Also:
# - WebP at quality 80: about a third of the bytes of the PNG/JPEG originals.
# - Proxy URLs: the image comes back in one request with a one-year cache
#   header. (Redirect URLs cost a second request, and point to a signed
#   address that expires after 5 minutes, so browsers can't keep the image.)
module LazyProductImageUrls
  WEB_FORMAT = { format: :webp, saver: { strip: true, quality: 80 } }.freeze

  def url(style = nil)
    # Unsaved images keep the original behaviour (Solidus falls back to "noimage").
    return super unless @attachment.attached? && @attachment.blob.persisted? && @attachment.variable?

    transformation = @transformations[style] || default_transformation(width, height)
    variant = @attachment.variant(transformation.merge(WEB_FORMAT))
    Rails.application.routes.url_helpers.rails_storage_proxy_path(variant, only_path: true)
  end
end

Rails.application.config.to_prepare do
  unless Spree::ActiveStorageAdapter::Attachment < LazyProductImageUrls
    Spree::ActiveStorageAdapter::Attachment.prepend(LazyProductImageUrls)
  end
end
