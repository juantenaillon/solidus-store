# frozen_string_literal: true

# Mood's own admin pages in the admin navigation. This file must load before
# solidus_admin.rb, which imports the backend menu (initializers run in
# alphabetical order).
Spree::Backend::Config.configure do |config|
  menu_item = config.class::MenuItem
  config.menu_items << menu_item.new(label: :reviews, icon: "ri-chat-quote-line", url: "/admin/reviews",
                                     match_path: "/reviews")
  config.menu_items << menu_item.new(label: :subscriptions, icon: "ri-repeat-line", url: "/admin/subscriptions",
                                     match_path: "/subscriptions")
  config.menu_items << menu_item.new(label: :catalog_imports, icon: "ri-upload-2-line", url: "/admin/catalog_imports",
                                     match_path: "/catalog_imports")
end
