# Two tabs components with the same titles, and a numeric title: the generated
# ids stay unique and usable as CSS selectors.
ActiveAdmin.register_page "Tabs" do
  menu false

  content do
    2.times do |index|
      tabs do
        tab("Summary") { para "Summary #{index + 1}" }
        tab(2024) do
          para "Year #{index + 1}"
          para "Year note #{index + 1}", id: "year-note-#{index + 1}"
        end
        tab("Explicit", id: "explicit-#{index + 1}") { para "Explicit #{index + 1}" }
      end
    end
    tabs do
      tab(:flow_links) { para "Flow links" }
    end
  end
end

# Comments markup in a tab of a nested tab, for the page objects' reveal_comments
# (test/page_objects_components_test.rb). The dummy has no comments table.
ActiveAdmin.register_page "Tabbed comments" do
  menu false

  content do
    tabs do
      tab("Details") { para "Details" }
      tab("History") do
        tabs do
          tab("Changes") { para "Changes" }
          tab("Notes") do
            div id: "active-admin-comments-form" do
              para "A comment", class: "tabbed-comment"
            end
          end
        end
      end
    end
  end
end
