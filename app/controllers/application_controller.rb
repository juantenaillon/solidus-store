class ApplicationController < ActionController::Base
  # A non-production site (SEARCH_NOINDEX=true) must never show up in search
  # results; the header also covers files and redirects, not just pages.
  after_action { response.headers["X-Robots-Tag"] = "noindex, nofollow" if SeoHelper.noindex_site? }
end
