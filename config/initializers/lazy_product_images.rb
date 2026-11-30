# frozen_string_literal: true

# Solidus builds a product image URL by resizing the image right there, while
# the page renders (Spree::ActiveStorageAdapter::Attachment#url calls
# `variant(...).processed`). A page showing ~20 product images then resizes all
# of them inside one request, which runs a 512 MB server out of memory.
#
# Return Active Storage's lazy representation URL instead: the page renders
# without touching any image, and each image is resized (once, then reused)
# when the browser requests it, spread across normal requests.
module LazyProductImageUrls
  def url(style = nil)
    # Unsaved images keep the original behaviour (Solidus falls back to "noimage").
    return super unless @attachment.attached? && @attachment.blob.persisted? && @attachment.variable?

    transformation = @transformations[style] || default_transformation(width, height)
    variant = @attachment.variant({ saver: { strip: true } }.merge(transformation))
    Rails.application.routes.url_helpers.rails_representation_path(variant, only_path: true)
  end
end

Rails.application.config.to_prepare do
  unless Spree::ActiveStorageAdapter::Attachment < LazyProductImageUrls
    Spree::ActiveStorageAdapter::Attachment.prepend(LazyProductImageUrls)
  end
end
