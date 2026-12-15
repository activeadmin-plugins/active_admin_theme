# Browser test (headless Chrome): depends_keep_value, depends_empty_param,
# result attrs, and the sortable, clear and search switches of tom_select:,
# on the dependent lab page.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class SearchableSelectSwitchesTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  READY = ":not([data-searchable-select-loading])".freeze

  def setup
    page.current_window.resize_to(1280, 900)
  end

  def teardown
    Capybara.reset_sessions!
  end

  def ts(id, script)
    page.evaluate_script("(() => { const ts = document.getElementById(#{id.to_json}).tomselect; return #{script} })()")
  end

  def test_a_kept_value_survives_a_parent_change_and_carries_its_attrs
    visit "/admin/dependent_lab"
    assert_selector "#keep_city_id#{READY}[data-searchable-select-url]", visible: :all
    first = ts("keep_city_id", "Object.keys(ts.options)[1]")
    ts("keep_city_id", "ts.setValue(#{first.to_json})")
    option = find("#keep_city_id option[value='#{first}']", visible: :all)
    assert_equal "C#{first}", option[:"data-code"]
    assert_match(/\A\{"country_id":\d+\}\z/, option[:"data-payload"])

    check "keep_insured"
    assert_selector "#keep_city_id#{READY}", visible: :all
    assert_equal first, find("#keep_city_id", visible: :all).value
    assert_equal "C#{first}", find("#keep_city_id option[value='#{first}']", visible: :all)[:"data-code"]
  end

  def test_an_empty_parent_sends_its_empty_param
    visit "/admin/dependent_lab"
    assert_selector "#empty_city_id#{READY}", visible: :all
    refute find("#empty_city_id", visible: :all).disabled?
    requests = -> { page.evaluate_script("performance.getEntriesByType('resource').map((entry) => entry.name).filter((name) => name.includes('/admin/cities/'))") }
    assert(requests.call.any? { |url| url.include?("q%5Bcountry_id_null%5D=true") })

    page.execute_script("performance.clearResourceTimings()")
    find("#empty_country_id", visible: :all).find(:xpath, "..").find(".ts-control").click
    find(".ts-dropdown-content .option[data-value]", match: :first).click
    assert_selector "#empty_city_id#{READY}", visible: :all
    city_requests = requests.call
    assert(city_requests.any? { |url| url.include?("q%5Bcountry_id_eq%5D=") })
    assert(city_requests.none? { |url| url.include?("country_id_null") })
  end

  def test_sortable_drags_items_and_the_form_sends_their_order
    visit "/admin/dependent_lab"
    assert_selector "#lab-sortable + .ts-wrapper.plugin-drag_drop"
    assert_equal %w[3 1], ts("lab-sortable", "ts.items")
    order = page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      const ts = document.getElementById("lab-sortable").tomselect
      const [opus, g711] = ts.control.querySelectorAll(".item")
      g711.dispatchEvent(new DragEvent("dragstart", { bubbles: true }))
      setTimeout(() => {
        opus.dispatchEvent(new DragEvent("dragover", { bubbles: true, cancelable: true }))
        g711.dispatchEvent(new DragEvent("dragend", { bubbles: true }))
        done(Array.from(ts.input.selectedOptions, (option) => option.value))
      })
    JS
    assert_equal %w[1 3], order
    assert_equal %w[1 3], ts("lab-sortable", "ts.items")
  end

  def test_clear_and_search_can_be_switched_off
    visit "/admin/dependent_lab"
    wrapper = find("#lab-no-clear + .ts-wrapper")
    refute_includes wrapper[:class], "plugin-remove_button"
    refute_includes wrapper[:class], "plugin-dropdown_input"
    assert_equal "other", find("#lab-no-clear", visible: :all).value
    wrapper.find(".ts-control").click
    assert_selector ".ts-dropdown .option", text: "Fraud"
    assert_no_selector ".ts-dropdown input", visible: :visible
  end

  def test_a_short_list_hides_the_search_box_under_the_global_minimum
    visit "/admin/dependent_lab"
    assert_includes find("#lab-option-classes + .ts-wrapper")[:class], "plugin-dropdown_input"
    ActiveAdminTheme.searchable_select_search_min_options = 5
    visit "/admin/dependent_lab"
    refute_includes find("#lab-option-classes + .ts-wrapper")[:class], "plugin-dropdown_input"
    assert_includes find("#empty_country_id + .ts-wrapper")[:class], "plugin-dropdown_input"
  ensure
    ActiveAdminTheme.searchable_select_search_min_options = nil
  end

  def test_a_change_listener_reads_the_attrs_of_the_picked_option
    visit "/admin/dependent_lab"
    assert_selector "#keep_city_id#{READY}[data-searchable-select-url]", visible: :all
    page.execute_script("document.addEventListener('change', (event) => { if (event.target.id === 'keep_city_id') window.code = event.target.selectedOptions[0].dataset.code ?? 'none' }, true)")
    first = ts("keep_city_id", "Object.keys(ts.options)[1]")
    ts("keep_city_id", "ts.setValue(#{first.to_json})")
    assert_equal "C#{first}", page.evaluate_script("window.code")
  end

  def requests(path)
    page.evaluate_script("performance.getEntriesByType('resource').map((entry) => entry.name)").select { |url| url.include?(path) }
  end

  # The throttle of a load is 300ms; a second load would show after it.
  def settled_requests(path)
    sleep 0.8
    requests(path)
  end

  def test_a_disabled_load_all_select_loads_once_it_is_enabled
    visit "/admin/dependent_lab"
    assert_selector "#held_street_id + .ts-wrapper.disabled"
    assert_selector "#keep_city_id#{READY}", visible: :all
    page.execute_script("performance.clearResourceTimings()")
    assert_equal 0, ts("held_street_id", "Object.keys(ts.options).length")
    ts("held_street_id", "ts.enable()")
    assert_selector "#held_street_id#{READY}", visible: :all
    assert_equal 1, settled_requests("/with_attrs_options").size
    assert_equal 5, ts("held_street_id", "Object.keys(ts.options).length")
    ts("held_street_id", "(ts.disable(), ts.enable())")
    assert_equal 1, settled_requests("/with_attrs_options").size
  end

  def test_a_disabled_child_loads_once_with_the_value_of_its_parent
    visit "/admin/dependent_lab"
    countries = Country.order(:id).first(2).map(&:id)
    of = ->(id) { settled_requests("/admin/cities/all_options").select { |url| url.include?("q%5Bcountry_id_eq%5D=#{id}&") || url.end_with?("q%5Bcountry_id_eq%5D=#{id}") } }
    assert_selector "#held_city_id + .ts-wrapper.disabled"
    assert_empty of.(countries[0])
    ts("held_city_id", "ts.enable()")
    assert_equal 1, of.(countries[0]).size
    assert_equal City.where(country_id: countries[0]).count, ts("held_city_id", "Object.keys(ts.options).length")

    # A parent that changes first enables the child, and the load still runs once.
    visit "/admin/dependent_lab"
    assert_selector "#held_city_id + .ts-wrapper.disabled"
    ts("held_country_id", "(ts.addOption({id: #{countries[1]}, text: 'Second'}), ts.setValue('#{countries[1]}'))")
    assert_selector "#held_city_id#{READY}", visible: :all
    assert_equal 1, of.(countries[1]).size
    assert_empty of.(countries[0])
  end

  def test_a_short_select_that_creates_options_keeps_its_input
    ActiveAdminTheme.searchable_select_search_min_options = 5
    visit "/admin/dependent_lab"
    find("#lab-create + .ts-wrapper .ts-control > input").send_keys("rush")
    find("#lab-create + .ts-wrapper .create").click
    assert_equal ["rush"], ts("lab-create", "ts.items")
    assert_includes find("#lab-create-one + .ts-wrapper")[:class], "plugin-dropdown_input"
    assert_no_selector "#lab-multiple + .ts-wrapper .ts-control > input"
  ensure
    ActiveAdminTheme.searchable_select_search_min_options = nil
  end

  def test_the_form_placeholder_text_is_opt_in
    placeholder = ->(id) { ts(id, "ts.settings.placeholder || ''") }
    visit "/admin/orders/new"
    assert_equal "", placeholder.("order_country_id")
    I18n.backend.store_translations(:en, active_admin_theme: {searchable_select: {form_placeholder: "Choose"}})
    visit "/admin/orders/new"
    assert_equal "Choose", placeholder.("order_country_id")
    assert_equal "Choose", placeholder.("order_status")
    assert_equal "Search customers", placeholder.("order_customer_id")
    assert_equal "Select a country first", placeholder.("order_city_id")
    visit "/admin/orders"
    assert_equal "Any", placeholder.("q_status")
  ensure
    I18n.backend.store_translations(:en, active_admin_theme: {searchable_select: {form_placeholder: ""}})
  end

  def test_a_disabled_or_locked_select_with_a_value_shows_no_remove_button
    visit "/admin/dependent_lab"
    one = find("#lab-disabled-one + .ts-wrapper.disabled.plugin-remove_button")
    assert one.has_css?(".item", exact_text: "other")
    assert one.has_no_css?(".remove")
    assert one.has_css?(".remove", visible: :hidden)
    assert_equal "32px", page.evaluate_script("getComputedStyle(arguments[0].querySelector('.ts-control')).paddingRight", one)
    many = find("#lab-disabled-many + .ts-wrapper.disabled")
    assert many.has_css?(".item", count: 2)
    assert many.has_no_css?(".remove")

    page.execute_script(<<~JS)
      const select = document.getElementById("lab-create-one")
      select.tomselect.addItem("gift")
      select.tomselect.lock()
    JS
    locked = find("#lab-create-one + .ts-wrapper.locked")
    assert locked.has_css?(".item", exact_text: "gift")
    assert locked.has_no_css?(".remove")
  end
end
