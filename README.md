# Mood store: Solidus proof of concept

A proof of concept that recreates mood.com's store on [Solidus](https://solidus.io)
(open-source e-commerce on Ruby on Rails).

## Status: finished, kept as a reference

Work on this proof of concept stopped in December 2026. Mood is building its
store on WooCommerce instead, mainly because WooCommerce has maintained
ShipStation and payment integrations ready to install, and fits the team's
skills. This repo stays as a working reference for that build: the pages show
how the store should look and behave, and the tests list the rules and edge
cases.

- **Staging** (32 of Mood's products, hidden from search engines):
  https://solidus-store-staging-d8g8.onrender.com
- **Production** was never launched. It has no products and is hidden from
  search engines (`SEARCH_NOINDEX=true`).

## What it does

| Area | What's built | Where to look |
|---|---|---|
| Age gate | 21+ question as an overlay on browsing pages (redirect elsewhere); works without JavaScript | `app/controllers/concerns/age_gate.rb`, `app/views/shared/_age_gate_overlay.html.erb` |
| Per-state rules | Shopper picks a delivery state; products only show and sell where they can ship ("Allowed states" property); checkout re-checks | `app/models/mood/state_availability.rb`, `app/models/mood/order_compliance.rb`, `ship_states_controller.rb` |
| Home page | Shop-by-need mood tiles with photos, bestsellers and bundles, product formats, press band, quiz banner | `app/views/home`, `app/models/mood/storefront.rb` |
| Product listing | Grouped by product type, Type and Mood filters, one page per type and per mood (`/products?mood=sleepy`) | `products_controller.rb`, `app/views/products/index.html.erb` |
| Product cards | Mood tags and potency (Low / Mid / Strong) on the image, star rating with half stars, two-line titles so cards line up | `app/components/product_card_component.*`, `app/models/mood/card_facts.rb` |
| Product page | Gallery, rating summary, on-site reviews with admin moderation | `app/views/products/show.html.erb`, `app/models/mood/review.rb` |
| Quiz | Three questions (goal, format, strength), then six ranked products | `app/models/mood/quiz.rb` |
| Subscriptions | Subscribe and save: every 4 or 8 weeks, 25% off the first order and 15% off renewals, with an admin list (renewals can't charge yet: no payment processor) | `app/models/mood/subscription*.rb` |
| Catalog import | Upload a Matrixify (Shopify) export in the admin | `/admin/catalog_imports`, `app/controllers/admin/catalog_imports_controller.rb` |
| SEO and AI agents | Canonical URLs, noindex outside production, Open Graph, product structured data, `/sitemap.xml`, `/robots.txt`, `/llms.txt` | `app/helpers/seo_helper.rb`, `discovery_controller.rb` |
| Performance | WebP images in right-sized variants, no lazy-loading above the fold, self-hosted font, batched card queries. Mobile Lighthouse on staging: 96–99 | `config/initializers/lazy_product_images.rb`, `spec/requests/listing_queries_spec.rb` |

Design follows the Mood Design System in Figma: the CSS variables in
`app/assets/stylesheets/application.tailwind.css` use the same names. DM Sans
stands in for the licensed Centra No2 font.

**Not built:** payments (no processor connected), order emails, ShipStation,
image storage outside the server's disk, and the full catalog on staging
(a random 20% of Mood's products is loaded, to fit the 512 MB server).

## Run it locally

Needs Ruby 3.4.13 (via [mise](https://mise.jdx.dev)), PostgreSQL 17 and
libvips.

```bash
bin/setup
bin/dev
```

The store runs at http://localhost:3000 and the admin at
http://localhost:3000/admin. Load sample products with
`bin/rails spree_sample:load`.

## Tests and CI

```bash
COVERAGE=1 bundle exec rspec
bin/rubocop
bin/brakeman
```

GitHub Actions runs the tests (coverage must stay at or above 97% of lines and
85% of branches), Rubocop, security scans of the Ruby and JavaScript
dependencies, and a Docker build with a smoke test of the production image.

## Deployment

`render.yaml` defines two Render environments:

- **staging** deploys automatically after every merge to `main`, once all CI
  checks pass.
- **production** only deploys by hand from the Render dashboard.

| Setting | Purpose |
|---|---|
| `DATABASE_URL`, `SECRET_KEY_BASE` | Set by Render |
| `ADMIN_EMAIL`, `ADMIN_PASSWORD` | First admin user, entered when the Blueprint is applied |
| `SOLIDUS_SAMPLE_DATA` | `true` on staging: loads sample products on first boot |
| `SEARCH_NOINDEX` | `true` keeps every page out of search engines |
| `APP_HOST` | The public domain, for canonical URLs and the sitemap (unset: the request's host) |

The repo is public: never commit catalog exports, customer data or secrets.
