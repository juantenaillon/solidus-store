# frozen_string_literal: true

# solidus_legacy_promotions 4.8.1 renders the admin Promotions list with
# `set_page_and_extract_portion_from`, which the newest solidus_admin (0.5.1)
# doesn't have: it paginates with `paginate`. Without this, Admin → Promotions
# raises NoMethodError (500). Provide the missing method on top of `paginate`.
# Remove once a solidus_admin release includes it.
module SolidusAdminPaginationCompat
  def set_page_and_extract_portion_from(records, ordered_by: nil, per_page: SolidusAdmin::ControllerHelpers::Pagination::DEFAULT_PER_PAGE)
    @page = paginate(records, ordered_by: ordered_by, per_page: per_page)
  end
end

Rails.application.config.to_prepare do
  unless SolidusAdmin::BaseController.method_defined?(:set_page_and_extract_portion_from) ||
         SolidusAdmin::BaseController.private_method_defined?(:set_page_and_extract_portion_from)
    SolidusAdmin::BaseController.include(SolidusAdminPaginationCompat)
  end
end
