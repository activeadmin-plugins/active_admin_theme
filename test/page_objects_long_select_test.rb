# Browser test (headless Chrome): the searchable select page objects type into a
# plain select with about 600 options and wait for Tom Select to filter them.
require_relative "page_objects_helper"

class PageObjectsLongSelectTest < PageObjectsTestCase
  class Zone < ActiveAdminPageObjects::Page
    set_url "/admin/long_select"

    section :form, ActiveAdminPageObjects::Form, "#long-select" do
      field :time_zone, "Time zone", ActiveAdminTheme::PageObjects::SearchableSelectField
    end
  end

  def field
    Zone.new.tap(&:load).form.field(:time_zone)
  end

  def kirov
    page.evaluate_script("[...document.querySelectorAll('#zone_time_zone option')].map((o) => o.text).find((t) => t.startsWith('Europe/Kirov'))")
  end

  def test_search_returns_once_the_list_is_filtered
    zone = field
    assert_operator page.evaluate_script("document.querySelectorAll('#zone_time_zone option').length"), :>=, 600
    zone.search("Kirov")
    assert_equal [kirov], zone.dropdown_options
  end

  def test_fill_picks_a_part_of_a_label
    zone = field
    assert_equal kirov, zone.fill("Europe/Kirov", exact: false)
    assert_equal kirov, zone.selected
  end

  # As when the long list renders late: the first keystroke is wiped.
  def test_text_wiped_by_the_widget_is_typed_again
    zone = field
    zone.open
    page.execute_script(<<~JS)
      const input = document.querySelector("#long-select .dropdown-input")
      input.addEventListener("input", () => { input.value = ""; input.dispatchEvent(new Event("input")) }, {once: true})
    JS
    zone.search("Kirov")
    assert_equal "Kirov", find("#long-select .dropdown-input").value
    assert_equal [kirov], zone.dropdown_options
  end
end
