# frozen_string_literal: true

# Every page worth a search result: home, listings by type and by mood, the
# quiz, category pages and every product that can be bought.
xml.instruct! :xml, version: "1.0", encoding: "UTF-8"
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9" do
  page = ->(path, lastmod: nil) do
    xml.url do
      xml.loc absolute_url(path)
      xml.lastmod lastmod.to_date.iso8601 if lastmod
    end
  end

  page.call("/")
  page.call(products_path)
  @catalog.types.each { |type| page.call(products_path(type: type.slug)) }
  @catalog.moods.each { |mood| page.call(products_path(mood: mood.permalink.split("/").last)) }
  page.call(quiz_path)
  @catalog.taxons.each { |taxon| page.call(nested_taxons_path(taxon.permalink), lastmod: taxon.updated_at) }
  @catalog.products.each { |product| page.call(product_path(product), lastmod: product.updated_at) }
end
