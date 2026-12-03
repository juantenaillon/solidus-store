# frozen_string_literal: true

# Toggle links for the Type and Mood filters on /products.
module ProductFiltersHelper
  def filter_selected?(name, value)
    params[name].to_s.split(",").include?(value)
  end

  # The products page URL with `value` added to or removed from filter `name`,
  # keeping every other filter (search, price, the other group).
  def toggle_filter_path(name, value)
    current = params[name].to_s.split(",").compact_blank
    updated = current.include?(value) ? current - [ value ] : current + [ value ]
    query = request.query_parameters.except("page", name.to_s)
    query[name] = updated.join(",") if updated.any?
    products_path(query)
  end

  # The page for a single product type, keeping the mood filter and search.
  def type_page_path(type)
    products_path(request.query_parameters.except("page", "type").merge("type" => type.slug))
  end

  def clear_filters_path
    products_path(request.query_parameters.slice("keywords"))
  end
end
