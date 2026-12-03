# frozen_string_literal: true

require "rails_helper"

# The icon sprite only holds the icons the storefront uses (the full RemixIcon
# sprite is 900 KB). A view that starts using another icon must add it.
RSpec.describe "Icon sprite" do
  it "has every icon the views refer to" do
    sprite = Rails.root.join("app/assets/images/remixicon.symbol.svg").read
    available = sprite.scan(/<symbol [^>]*id="(ri-[a-z0-9-]+)"/).flatten
    used = Rails.root.glob("app/{views,components}/**/*.erb")
                .flat_map { |file| file.read.scan(/remixicon\.symbol\.svg['")\s%>]*#(ri-[a-z0-9-]+)/).flatten }.uniq

    expect(used).not_to be_empty
    expect(used - available).to eq([])
    expect(sprite.bytesize).to be < 20_000
  end
end
