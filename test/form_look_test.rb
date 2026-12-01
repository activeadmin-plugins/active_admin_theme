# Browser test (headless Chrome): form buttons, the filter buttons and the link
# list keep the theme 3.x look.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class FormLookTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  BUTTON = "rgb(44, 112, 159)".freeze

  def setup
    page.current_window.resize_to(1280, 900)
  end

  def teardown
    Capybara.reset_sessions!
  end

  def style(selector, property)
    page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json})).#{property}")
  end

  def rect(selector)
    page.evaluate_script("(r => [r.left, r.right, r.top, r.bottom])(document.querySelector(#{selector.to_json}).getBoundingClientRect())")
  end

  def test_tabs_and_panel_toggles_in_a_form_keep_their_look
    visit "/admin/form_panels"
    assert_selector "#form-panels .aat-tab"
    assert_equal BUTTON, style("#form-panels [type=submit]", "backgroundColor")
    refute_equal BUTTON, style("#form-panels .aat-tab", "backgroundColor")
    assert_equal "rgba(0, 0, 0, 0)", style("#form-panels .aat-panel-toggle", "backgroundColor")
    refute_equal "rgb(255, 255, 255)", style("#form-panels .aat-panel-toggle", "color")
  end

  def test_tabs_in_a_form_keep_their_look_in_dark_mode
    visit "/admin/form_panels"
    page.execute_script("document.documentElement.classList.add('dark')")
    refute_equal BUTTON, style("#form-panels .aat-tab", "backgroundColor")
    assert_equal "rgba(0, 0, 0, 0)", style("#form-panels .aat-panel-toggle", "backgroundColor")
  end

  def test_empty_values_are_as_bright_as_v3_in_dark_mode
    visit "/admin/components"
    page.execute_script("document.documentElement.classList.add('dark')")
    assert_equal "rgb(187, 187, 187)", style("#pre-wrap-blank .attributes-table-empty-value", "color")
  end

  def test_a_panel_after_the_form_actions_has_a_gap
    visit "/admin/form_panels"
    gap = rect("#form-result")[2] - rect("#form-panels [type=submit]")[3]
    assert_operator gap, :>=, 12
  end

  def test_filter_buttons_share_the_sidebar_width
    visit "/admin/customers"
    form = rect(".filters-form-buttons")
    submit = rect(".filters-form-submit")
    clear = rect(".filters-form-clear")
    assert_in_delta submit[1] - submit[0], clear[1] - clear[0], 1
    assert_in_delta form[0], submit[0], 1
    assert_in_delta form[1], clear[1], 1
    refute_equal "none", style(".filters-form-clear", "borderTopStyle")
  end

  def muted
    hex = page.evaluate_script("getComputedStyle(document.documentElement).getPropertyValue('--aat-text-muted').trim()")
    "rgb(#{hex.delete_prefix("#").scan(/../).map { |pair| pair.to_i(16) }.join(", ")})"
  end

  def test_scope_counts_are_a_bold_muted_number_without_a_badge
    visit "/admin/customers"
    assert_equal Customer.count.to_s, find(".scopes a", text: "All").find(".scopes-count").text
    assert_equal %w[none none], page.evaluate_script("['::before', '::after'].map((p) => getComputedStyle(document.querySelector('.scopes-count'), p).content)")
    assert_equal style(".scopes a", "fontSize"), style(".scopes-count", "fontSize")
    assert_equal "700", style(".scopes-count", "fontWeight")
    [false, true].each do |dark|
      page.execute_script("document.documentElement.classList.toggle('dark', #{dark})")
      assert_equal "rgba(0, 0, 0, 0)", style(".scopes-count", "backgroundColor")
      assert_equal muted, style(".scopes-count", "color"), "dark: #{dark}"
    end
    assert_selector ".scopes a", text: "Closed"
    refute find(".scopes a", text: "Closed").has_selector?(".scopes-count", wait: false)
  end

  def test_link_list_has_no_rules_between_links
    visit "/admin/customers/1"
    assert_selector ".aat-link-list li"
    assert_equal "0px", style(".aat-link-list li", "borderBottomWidth")
  end
end
