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

  def assert_centered_cap(selector)
    left, right = rect(selector)
    assert_in_delta 960, right - left, 1
    assert_in_delta 1920 - right, left, 1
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

  def test_a_page_form_stops_at_the_max_width_and_centers
    page.current_window.resize_to(1920, 1080)
    visit "/admin/orders/new"
    left, right = rect("#new_order")
    assert_in_delta 960, right - left, 1
    assert_in_delta 1920 - right, left, 1
    # A form in a panel keeps the panel's width.
    visit "/admin/dependent_lab"
    assert_operator rect("#lab-listed").then { |l, r| r - l }, :>, 1800
  end

  def test_a_form_from_an_app_partial_stops_at_the_max_width
    page.current_window.resize_to(1920, 1080)
    ["new", "#{Customer.first.id}/edit"].each do |path|
      visit "/admin/partial_customers/#{path}"
      assert_centered_cap "#partial-form"
    end
  end

  def test_a_failed_save_keeps_the_max_width
    page.current_window.resize_to(1920, 1080)
    visit "/admin/partial_customers/new"
    click_button "Create Customer"
    assert_selector "#partial-form .inline-errors"
    assert_centered_cap "#partial-form"
    visit "/admin/customers/#{Customer.first.id}/edit"
    fill_in "Name", with: ""
    click_button "Update Customer"
    assert_selector "#edit_customer .inline-errors"
    assert_centered_cap "#edit_customer"
  end

  def test_a_form_on_a_custom_page_fills_the_page
    page.current_window.resize_to(1920, 1080)
    visit "/admin/form_sections"
    left, right = rect("#form-sections")
    assert_operator right - left, :>, 1800
  end

  OWN_WIDTH_FIELDS = ["#own_text", "#own_select ~ .ts-wrapper", "#own_date"].freeze

  def width(selector)
    left, right = rect(selector)
    right - left
  end

  def add_css(css)
    page.execute_script("document.head.append(Object.assign(document.createElement('style'), {textContent: #{css.to_json}}))")
  end

  def test_every_field_on_a_wide_page_stops_at_the_max_width_at_the_left
    page.current_window.resize_to(1920, 1080)
    visit "/admin/form_sections"
    assert_selector "#own_date ~ .aat-date-input-button"
    left = rect("#hint_text").first
    (["#hint_text", "#hint_select", "#hint_searchable ~ .ts-wrapper", "#hint_textarea"] + OWN_WIDTH_FIELDS).each do |field|
      assert_in_delta 960, width(field), 1, field
      assert_in_delta left, rect(field).first, 1, field
    end
    assert_operator width("#hint_checkbox"), :<, 20
  end

  # The demo has no Trix: bare elements, shown as blocks as trix.css does.
  def test_a_trix_editor_and_its_toolbar_stop_at_the_field_max_width
    page.current_window.resize_to(1920, 1080)
    visit "/admin/form_sections"
    page.execute_script("document.querySelector('#hint_textarea').insertAdjacentHTML('beforebegin', '<trix-toolbar style=\"display: block\">Tools</trix-toolbar><trix-editor style=\"display: block\">Text</trix-editor>')")
    %w[trix-toolbar trix-editor].each { |tag| assert_in_delta 960, width(tag), 1, tag }
    add_css(":root { --aat-field-max-width: 30rem; }")
    %w[trix-toolbar trix-editor].each { |tag| assert_in_delta 480, width(tag), 1, tag }
  end

  def test_a_class_changes_the_width_of_one_field
    page.current_window.resize_to(1920, 1080)
    visit "/admin/form_sections"
    assert_selector "#own_date ~ .aat-date-input-button"
    {"none" => 1856, "20rem" => 320}.each do |max, expected|
      add_css("@layer utilities { .own-width { max-width: #{max}; } }")
      OWN_WIDTH_FIELDS.each { |field| assert_in_delta expected, width(field), 1, "#{field} #{max}" }
      # The calendar button stays inside the field's end.
      assert_in_delta 4, rect("#own_date")[1] - rect("#own_date ~ .aat-date-input-button")[1], 1
      assert_in_delta 960, width("#hint_text"), 1
    end
  end

  def test_the_field_max_width_follows_the_form_property_until_it_is_set
    page.current_window.resize_to(1920, 1080)
    visit "/admin/form_sections"
    add_css("#form-sections { --aat-form-max-width: 75rem; }")
    assert_in_delta 1200, width("#hint_text"), 1
    add_css(":root { --aat-field-max-width: 30rem; }")
    assert_in_delta 480, width("#hint_text"), 1
  end

  def test_a_field_fills_a_wide_dialog
    page.current_window.resize_to(1920, 1080)
    visit "/admin/confirm_dialog"
    add_css("#typed-confirm .aat-confirm-panel { --aat-confirm-width: 90rem; }")
    click_button "Refund order"
    assert_selector "#typed-confirm-refund_note", visible: true
    assert_operator width("#typed-confirm-refund_note"), :>, 1300
  end

  def test_the_form_max_width_is_a_property_an_app_can_change
    page.current_window.resize_to(1920, 1080)
    visit "/admin/orders/new"
    page.execute_script("document.querySelector('#new_order').style.setProperty('--aat-form-max-width', '90rem')")
    left, right = rect("#new_order")
    assert_in_delta 1440, right - left, 1
    page.execute_script("document.documentElement.style.setProperty('--aat-form-max-width', 'none'); document.querySelector('#new_order').removeAttribute('style')")
    left, right = rect("#new_order")
    assert_operator right - left, :>, 1800
  end

  def test_an_app_class_on_the_form_overrides_the_max_width
    page.current_window.resize_to(1920, 1080)
    visit "/admin/orders/new"
    page.execute_script(<<~JS)
      const style = document.createElement("style")
      style.textContent = ".wide-form { --aat-form-max-width: none; } form.formtastic.narrow-form { max-width: 30rem; }"
      document.head.append(style)
      document.querySelector("#new_order").classList.add("wide-form")
    JS
    left, right = rect("#new_order")
    assert_operator right - left, :>, 1800
    page.execute_script("document.querySelector('#new_order').classList.replace('wide-form', 'narrow-form')")
    left, right = rect("#new_order")
    assert_in_delta 480, right - left, 1
    assert_in_delta 1920 - right, left, 1
  end

  def test_utility_classes_on_the_form_override_the_max_width
    page.current_window.resize_to(1920, 1080)
    visit "/admin/orders/new"
    page.execute_script(<<~JS)
      const style = document.createElement("style")
      style.textContent = "@layer utilities { .uncapped { max-width: none; margin-inline: 0; } }"
      document.head.append(style)
      document.querySelector("#new_order").classList.add("uncapped")
    JS
    left, right = rect("#new_order")
    assert_operator right - left, :>, 1800
  end

  def test_a_narrow_page_form_takes_the_whole_width
    page.current_window.resize_to(390, 844)
    visit "/admin/orders/new"
    left, right = rect("#new_order")
    assert_operator right - left, :>, 350
  end

  def test_every_form_section_with_fields_is_a_box
    visit "/admin/form_sections"
    %w[#titled #nested #untitled #with-for .has-many-fields #in-tab #in-panel].each do |section|
      assert_equal ["1px", "1px", "rgb(255, 255, 255)"], [style(section, "borderTopWidth"), style(section, "borderInlineStartWidth"), style(section, "backgroundColor")], section
    end
    assert_equal "0px", style("#empty", "borderTopWidth")
    assert_equal "0px", style("fieldset.actions", "borderTopWidth")
  end

  # `f.inputs "Title", for:` renders Formtastic's legend, without ActiveAdmin's fieldset-title class.
  def test_a_section_title_is_a_bar_across_the_box
    visit "/admin/form_sections"
    %w[#titled #nested #with-for #in-tab].each do |section|
      left, right, top, = rect(section)
      bar = rect("#{section} > legend")
      assert_equal [left + 1, right - 1, top + 1], bar.first(3), section
      assert_equal bar.last, rect("#{section} > ol")[2], section
      assert_equal ["700", "rgb(247, 249, 251)"], [style("#{section} > legend", "fontWeight"), style("#{section} > legend", "backgroundColor")], section
    end
  end

  def test_form_sections_have_one_gap
    visit "/admin/form_sections"
    gap = ->(above, below) { (rect(below)[2] - rect(above)[3]).round }
    assert_equal [12, 12], [gap.call("#titled", "#untitled"), gap.call("#untitled", "#with-for")]
    assert_equal 0, style("#in-panel", "marginBottom").to_i
    assert_equal 0, style("#in-tab", "marginBottom").to_i
  end

  def test_hints_and_errors_sit_close_to_their_input
    visit "/admin/form_sections"
    assert_selector "#hints .ts-wrapper"
    gaps = page.evaluate_script(<<~JS)
      [...document.querySelectorAll("#hints :is(.inline-hints, .inline-errors)")].map((note) => {
        const above = [...note.parentElement.children].filter((el) => el.getBoundingClientRect().height > 2 && el.compareDocumentPosition(note) & 4).pop()
        return [note.textContent, Math.round(note.getBoundingClientRect().top - above.getBoundingClientRect().bottom)]
      })
    JS
    notes = ["Text", "Select", "Searchable select", "Textarea", "Checkbox", "can't be blank", "Text with an error"]
    assert_equal notes.to_h { |text| [text, 2] }, gaps.to_h
  end

  def test_formtastic_cancel_looks_like_the_active_admin_cancel_link
    visit "/admin/form_sections"
    look = ->(selector) { %w[color fontWeight textDecorationLine lineHeight].map { |property| style(selector, property) } }
    %w[remove add].each do |change|
      page.execute_script("document.documentElement.classList.#{change}('dark')")
      assert_equal look.call(".cancel-link"), look.call(".link_action > a")
    end
    assert_equal "none", style(".link_action > a", "textDecorationLine")
  end

  # Contrast ratio (WCAG 2) of the text of +selector+ against the first
  # opaque background behind it.
  def contrast(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const rgb = (value) => value.match(/[\\d.]+/g).map(Number)
        const lum = ([r, g, b]) => [r, g, b].map((c) => { c /= 255; return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4 })
          .reduce((sum, c, i) => sum + c * [0.2126, 0.7152, 0.0722][i], 0)
        let el = document.querySelector(#{selector.to_json})
        const fg = lum(rgb(getComputedStyle(el).color))
        while (el && (rgb(getComputedStyle(el).backgroundColor)[3] === 0)) el = el.parentElement
        const bg = lum(rgb(getComputedStyle(el || document.body).backgroundColor))
        return (Math.max(fg, bg) + 0.05) / (Math.min(fg, bg) + 0.05)
      })()
    JS
  end

  def test_empty_values_are_dimmer_than_values_but_readable_in_dark_mode
    visit "/admin/components"
    page.execute_script("document.documentElement.classList.add('dark')")
    empty = "#pre-wrap-blank .attributes-table-empty-value"
    assert_equal "rgb(138, 146, 156)", style(empty, "color")
    assert_operator contrast(empty), :>=, 4.5
    assert_operator contrast(empty), :<, contrast("#pre-wrap") / 2
  end

  def test_empty_values_are_dimmer_than_values_but_readable_in_light_mode
    visit "/admin/components"
    empty = "#pre-wrap-blank .attributes-table-empty-value"
    assert_equal "rgb(143, 150, 158)", style(empty, "color")
    assert_operator contrast(empty), :>=, 2.95
    assert_operator contrast(empty), :<, contrast("#pre-wrap") / 2
  end

  def test_login_card_gets_the_theme_box_and_an_empty_host_div_none
    visit "/login_preview"
    assert_equal "1px", style("#login-card", "borderTopWidth")
    assert_equal "rgb(224, 228, 233)", style("#login-card", "borderTopColor")
    assert_equal "0px", style("#host-empty-wrapper", "borderTopWidth")
    assert_equal "rgba(0, 0, 0, 0)", style("#host-empty-wrapper", "backgroundColor")
  end

  def test_index_without_toolbar_content_starts_level_with_the_sidebar
    visit "/admin/quiet_orders"
    assert_selector ".index-data-table-toolbar", visible: :all
    assert_no_selector ".index-data-table-toolbar"
    assert_in_delta rect("[data-aat-sidebar]")[2], rect(".data-table")[2], 1

    visit "/admin/customers"
    assert_selector ".index-data-table-toolbar .scopes"
  end

  def test_sort_marks_are_muted_apart_from_the_column_title
    visit "/admin/customers?order=id_desc"
    sorted = "th[data-sort-direction] > a"
    unsorted = "th[data-sortable]:not([data-sort-direction]) > a"
    icon = ->(selector, property) { page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json}), '::after').#{property}") }
    assert_equal "rgb(107, 113, 119)", icon.(sorted, "backgroundColor")
    assert_equal "1", icon.(sorted, "opacity")
    assert_equal "0.5", icon.(unsorted, "opacity")
    refute_equal style(sorted, "color"), icon.(sorted, "backgroundColor")

    page.execute_script("document.documentElement.classList.add('dark')")
    assert_equal "rgb(176, 184, 194)", icon.(sorted, "backgroundColor")
  end

  def test_theme_button_classes_work_outside_action_items_and_forms
    visit "/admin/components"
    %w[#aa-class-button #theme-button #form-submit-button].each do |button|
      assert_equal BUTTON, style(button, "backgroundColor"), button
      assert_equal "rgb(255, 255, 255)", style(button, "color"), button
    end
    assert_equal "rgb(240, 242, 245)", style("#secondary-button", "backgroundColor")
    assert_equal "rgb(50, 53, 55)", style("#secondary-button", "color")
    assert_equal style("#theme-button", "height"), style("#secondary-button", "height")

    page.execute_script("document.documentElement.classList.add('dark')")
    assert_equal BUTTON, style("#aa-class-button", "backgroundColor")
    assert_equal "rgb(255, 255, 255)", style("#aa-class-button", "color")
    assert_equal "rgb(44, 49, 55)", style("#secondary-button", "backgroundColor")
  end

  def test_a_long_pre_in_an_attributes_table_scrolls_inside_its_cell
    visit "/admin/components"
    long = "#pre-long-row tr:first-child pre"
    assert_equal "384px", style(long, "maxHeight")
    assert page.evaluate_script("(p => p.scrollHeight > p.clientHeight && p.clientHeight <= 384)(document.querySelector(#{long.to_json}))")
    assert_equal "96px", style("#pre-long-row tr:last-child pre", "maxHeight")

    page.execute_script("document.documentElement.style.setProperty('--aat-attributes-pre-max-height', '10rem')")
    assert_equal "160px", style(long, "maxHeight")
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
