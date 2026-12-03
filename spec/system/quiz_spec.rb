# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Product quiz", type: :system do
  def taxon(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, name: name, taxonomy: taxonomy, parent: taxonomy.root)
  end

  before do
    create(:store)
    gummies = taxon("Categories", "Gummies")
    flower = taxon("Categories", "Flower")
    create(:product, name: "Sleep Gummies", taxons: [ gummies, taxon("Moods", "Sleepy") ])
    create(:product, name: "Chill Flower", taxons: [ flower, taxon("Moods", "Chill") ])
  end

  it "is offered at the bottom of the products page" do
    visit products_path
    within("[data-quiz-cta]") do
      expect(page).to have_content("Can't find what you're looking for?")
      # Decorative product-bundle photo behind the copy, in two sizes.
      expect(page).to have_css("img[alt=''][src*='quiz-bundle-1792'][srcset*='quiz-bundle-900']", visible: :all)
      click_link "Try our Quiz"
    end
    expect(page).to have_current_path(quiz_path)
  end

  it "asks three questions and recommends matching products" do
    visit quiz_path
    choose "Better Sleep", allow_label_click: true
    choose "Gummies", allow_label_click: true
    choose "Not sure", allow_label_click: true
    click_button "See my matches"

    expect(page).to have_css("[data-quiz-summary]", text: "Better Sleep Gummies")
    expect(all("ul.products-grid li .product-card_header").map(&:text).map(&:squish)).to eq([ "Sleep Gummies" ])
    expect(find("[data-card-note]").text).to eq("Best match: Better Sleep · Gummies")
  end

  it "sends unanswered visitors back to the questions" do
    visit results_quiz_path(goal: "sleepy")
    expect(page).to have_current_path(quiz_path)
  end

  it "says so when nothing matches" do
    visit results_quiz_path(goal: "chill", format: "gummies", strength: "any")
    expect(page).to have_content("Chill Flower")

    Spree::Product.find_each(&:destroy)
    visit results_quiz_path(goal: "chill", format: "gummies", strength: "any")
    expect(page).to have_content("We couldn't find a match for those answers.")
  end

  it "walks through one question at a time with JavaScript", :js do
    visit quiz_path
    expect(page).to have_content("Question 1 of 3")
    expect(page).not_to have_content("Question 2 of 3")

    find("label", text: "Better Sleep").click
    expect(page).to have_content("Question 2 of 3")
    click_button "Back"
    expect(page).to have_content("Question 1 of 3")
    click_button "Next"
    find("label", text: "Gummies").click
    find("label", text: "Not sure").click

    expect(page).to have_content("Your matches")
    expect(page).to have_content("Sleep Gummies")
  end
end
