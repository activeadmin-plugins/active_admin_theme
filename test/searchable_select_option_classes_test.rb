# Browser test (headless Chrome): Tom Select's option and item carry the
# classes and the data attribute of the native <option>, and the default style
# makes a filter extension's special option italic.
require_relative "page_objects_helper"

class SearchableSelectOptionClassesTest < PageObjectsTestCase
  WRAPPER = "#lab-option-classes + .ts-wrapper".freeze
  MARKED = "[data-filter-extensions-option='none']".freeze

  def test_the_option_and_the_item_carry_the_classes_and_the_data_attribute
    visit "/admin/dependent_lab"
    find("#{WRAPPER} .ts-control").click
    option = find("#{WRAPPER} .ts-dropdown .option#{MARKED}")
    assert_carries option
    assert_equal "italic", font_style(option)

    option.click
    item = find("#{WRAPPER} .ts-control .item#{MARKED}")
    assert_carries item
    assert_equal "italic", font_style(item)
  end

  def test_the_present_option_is_marked_too
    visit "/admin/dependent_lab"
    find("#{WRAPPER} .ts-control").click
    option = find("#{WRAPPER} .ts-dropdown .option[data-filter-extensions-option='present']")
    assert_includes option[:class].split, "filter-extensions-present"
    assert_equal "italic", font_style(option)
  end

  def test_marked_options_are_muted_in_light_and_dark_mode
    visit "/admin/dependent_lab"
    find("#{WRAPPER} .ts-control").click
    option = find("#{WRAPPER} .ts-dropdown .option#{MARKED}")
    plain = find("#{WRAPPER} .ts-dropdown .option", text: "Alpha")
    [false, true].each do |dark|
      page.execute_script("document.documentElement.classList.toggle('dark', #{dark})")
      muted = page.evaluate_script("getComputedStyle(document.documentElement).getPropertyValue('--aat-text-muted').trim()")
      assert_equal rgb(muted), color(option), "dark: #{dark}"
      refute_equal color(plain), color(option), "dark: #{dark}"
    end
  end

  def test_a_plain_option_stays_plain
    visit "/admin/dependent_lab"
    find("#{WRAPPER} .ts-control").click
    plain = find("#{WRAPPER} .ts-dropdown .option", text: "Alpha")
    refute_includes plain[:class].split, "custom-x"
    assert_nil plain["data-filter-extensions-option"]
    assert_equal "normal", font_style(plain)
  end

  private

  def assert_carries(element)
    classes = element[:class].split
    assert_includes classes, "filter-extensions-option"
    assert_includes classes, "filter-extensions-none"
    assert_includes classes, "custom-x"
    assert_equal "none", element["data-filter-extensions-option"]
  end

  def color(element)
    element.evaluate_script("getComputedStyle(this).color")
  end

  def rgb(hex)
    "rgb(#{hex.delete_prefix("#").scan(/../).map { |pair| pair.to_i(16) }.join(", ")})"
  end

  def font_style(element)
    element.evaluate_script("getComputedStyle(this).fontStyle")
  end
end
