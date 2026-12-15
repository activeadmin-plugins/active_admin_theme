# Browser test (headless Chrome): the confirm_dialog component opens, cancels, validates and submits.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class ConfirmDialogTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  PAGE = "/admin/confirm_dialog".freeze

  def setup
    page.current_window.resize_to(1280, 900)
  end

  def teardown
    Capybara.reset_sessions!
  end

  def open_dialog(id)
    visit PAGE
    find("[data-modal-target='#{id}']").click
    assert_selector "##{id}", visible: :visible
  end

  def test_opens_on_click_and_moves_focus_inside
    visit PAGE
    assert_no_selector "#plain-confirm", visible: :visible
    find("[data-modal-target='plain-confirm']").click
    assert_selector "#plain-confirm[role=dialog][aria-modal=true]", visible: :visible
    assert_selector "#plain-confirm-title", text: "Archive customer?"
    assert_equal "plain-confirm-title", find("#plain-confirm")["aria-labelledby"]
    assert_selector "#plain-confirm button.aat-confirm-cancel:focus"
  end

  def test_tab_loop_reaches_a_link_in_the_body
    open_dialog("link-confirm")
    assert_selector "#link-confirm button.aat-confirm-cancel:focus"
    page.send_keys([:shift, :tab])
    assert_selector "#link-confirm button.aat-confirm-submit:focus"
    page.send_keys([:shift, :tab])
    assert_selector "#link-confirm a.policy-link:focus"
    page.send_keys([:shift, :tab])
    assert_selector "#link-confirm button.aat-confirm-cancel:focus"
    page.send_keys(:tab)
    assert_selector "#link-confirm a.policy-link:focus"
  end

  def test_cancel_closes_without_submitting
    open_dialog("plain-confirm")
    click_button "Cancel"
    assert_no_selector "#plain-confirm", visible: :visible
    assert_current_path PAGE
    assert_selector "[data-modal-target='plain-confirm']:focus"
  end

  def test_escape_closes
    open_dialog("plain-confirm")
    page.send_keys(:escape)
    assert_no_selector "#plain-confirm", visible: :visible
    assert_current_path PAGE
  end

  def test_confirm_submits_the_entered_values
    open_dialog("fields-confirm")
    assert_selector "#fields-confirm-reason:focus"
    fill_in "Reason", with: "Duplicate account"
    fill_in "Short title", with: "Dup"
    select "High", from: "Priority"
    check "Notify customer"
    click_button "Send"
    assert_text "POST"
    assert_text '"reason":"Duplicate account"'
    assert_text '"title":"Dup"'
    assert_text '"priority":"high"'
    assert_text '"notify":"1"'
  end

  def test_confirm_uses_the_method_override
    open_dialog("delete-confirm")
    click_button "Delete", exact: true
    assert_text "DELETE"
  end

  def test_trigger_false_renders_the_modal_alone_and_an_outside_button_opens_it
    visit PAGE
    assert_no_selector ".aat-confirm:has(#external-confirm) .aat-confirm-trigger", visible: :all
    find("#external-trigger").click
    assert_selector "#external-confirm", visible: :visible
    assert_selector "#external-confirm button.aat-confirm-cancel:focus"
    click_button "Cancel"
    assert_no_selector "#external-confirm", visible: :visible
    assert_selector "#external-trigger:focus"
  end

  def test_trigger_false_needs_an_id
    error = assert_raises(ArgumentError) { render_dialog(title: "No id", url: "/x", trigger: false) }
    assert_match(/needs id/, error.message)
  end

  def test_params_submit_as_hidden_fields
    visit PAGE
    find("#external-trigger").click
    click_button "Confirm"
    assert_text "POST"
    assert_text '"source":"list"'
    assert_text '"ids":["3","4"]'
    assert_text '"options":{"keep":"newest"}'
  end

  def test_params_submit_with_a_get_form
    open_dialog("get-confirm")
    click_button "Confirm"
    assert_text 'GET {"scope":"active"}'
  end

  def test_helper_renders_the_dialog_in_an_action_item
    visit PAGE
    within("[data-test-action-items]") { click_button "Suspend customer" }
    assert_selector "#action-confirm", visible: :visible
    assert_selector "button.aat-confirm-trigger.action-item-button", text: "Suspend customer"
    assert_selector "#action-confirm p.suspend-note", text: "The customer cannot sign in until reactivated."
    # The trigger looks like the action items next to it.
    styles = %w[backgroundColor color fontSize paddingTop paddingLeft height].to_h do |property|
      [property, %w[.aat-confirm-trigger a].map { |target| page.evaluate_script("getComputedStyle(document.querySelector('#action-items #{target}')).#{property}") }]
    end
    styles.each { |property, (trigger, link)| assert_equal link, trigger, property }
    click_button "Confirm"
    assert_text "POST"
  end

  def test_required_field_blocks_submit
    open_dialog("fields-confirm")
    click_button "Send"
    assert_selector "#fields-confirm", visible: :visible
    assert_selector "#fields-confirm-reason[aria-invalid=true]"
    assert_current_path PAGE
    fill_in "Reason", with: "Now filled"
    assert_no_selector "#fields-confirm-reason[aria-invalid=true]"
    click_button "Send"
    assert_text "POST"
  end

  def test_required_field_rejects_spaces_only
    open_dialog("fields-confirm")
    fill_in "Reason", with: "   "
    click_button "Send"
    assert_selector "#fields-confirm", visible: :visible
    assert_current_path PAGE
  end

  def test_number_date_and_multiple_select_fields_submit_under_the_scope
    open_dialog("typed-confirm")
    assert_selector "#typed-confirm-refund_amount[type=number][name='refund[amount]'][min='0'][step='0.01']"
    assert_selector "#typed-confirm-refund_due_on[data-aat-date=date][name='refund[due_on]'][required]"
    assert_selector "#typed-confirm-refund_tags[multiple][name='refund[tags][]']"
    assert_selector "#typed-confirm-refund_note.aat-confirm-input.note-input[maxlength='20']"
    assert_selector "#typed-confirm-refund_meta_source[name='refund[meta][source]']"
    assert_equal ["Beta"], page.evaluate_script("Array.from(document.getElementById('typed-confirm-refund_tags').selectedOptions, (option) => option.text)")
    fill_in "Amount", with: "12.5"
    fill_in "Due date", with: Date.new(2026, 12, 31)
    select "Alpha", from: "Tags"
    click_button "Confirm"
    assert_text "POST"
    assert_text '"amount":"12.5"'
    assert_text '"due_on":"2026-12-31"'
    assert_text '"tags":["Alpha","Beta"]'
    assert_text '"meta":{"source":"admin"}'
  end

  def test_date_field_marked_required_blocks_submit
    open_dialog("typed-confirm")
    click_button "Confirm"
    assert_selector "#typed-confirm", visible: :visible
    assert_selector "#typed-confirm-refund_due_on[aria-invalid=true]"
    assert_current_path PAGE
  end

  def test_opening_dispatches_an_event_on_the_dialog
    visit PAGE
    page.execute_script(<<~JS)
      window.openEvents = []
      document.addEventListener("aat:confirm-dialog:open", (event) => {
        window.openEvents.push([event.target.id, event.detail.dialog.id, event.detail.trigger.id])
      })
    JS
    find("#external-trigger").click
    assert_selector "#external-confirm", visible: :visible
    assert_equal [["external-confirm", "external-confirm", "external-trigger"]], page.evaluate_script("window.openEvents")
  end

  def test_a_listener_of_the_open_event_can_fill_a_field_before_focus
    visit PAGE
    page.execute_script(<<~JS)
      document.addEventListener("aat:confirm-dialog:open", (event) => {
        event.detail.dialog.querySelector("input[type=number]").value = "42"
      })
    JS
    find("[data-modal-target='typed-confirm']").click
    assert_selector "#typed-confirm", visible: :visible
    assert_selector "#typed-confirm-refund_amount:focus"
    assert_equal "42", find("#typed-confirm-refund_amount").value
  end

  def test_a_searchable_select_first_gets_the_focus_on_its_control_closed
    open_dialog("searchable-confirm")
    assert_selector "#searchable-confirm .ts-wrapper.focus :focus"
    assert_no_selector "#searchable-confirm .ts-wrapper.dropdown-active"
    select = find("#searchable-confirm select", visible: :all)
    before = select.value
    find(":focus").send_keys("s")
    assert_selector "#searchable-confirm .ts-wrapper.dropdown-active"
    assert_equal "s", find("#searchable-confirm .dropdown-input").value
    # The search runs after Tom Select's refresh throttle.
    assert_selector "#searchable-confirm .ts-dropdown .option", count: 2
    assert_equal %w[Sales Support], all("#searchable-confirm .ts-dropdown .option").map(&:text)
    assert_equal before, select.value
    # Leaving and coming back with the keyboard opens it as usual.
    find(":focus").send_keys(:tab) # Closes the dropdown, back on the control.
    assert_no_selector "#searchable-confirm .ts-wrapper.dropdown-active"
    find(":focus").send_keys(:tab)
    assert_selector "#searchable-confirm input[name=note]:focus"
    find(":focus").send_keys([:shift, :tab])
    assert_selector "#searchable-confirm .ts-wrapper.dropdown-active"
  end

  # Tom Select copies aat-confirm-input to its wrapper; only the control draws a box.
  def test_a_searchable_select_has_one_box_like_the_other_fields
    open_dialog("searchable-confirm")
    style = ->(selector, prop) { page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json})).#{prop}") }
    assert_equal "0px", style.("#searchable-confirm .ts-wrapper", "borderTopWidth")
    assert_equal "0px", style.("#searchable-confirm .ts-wrapper", "paddingTop")
    assert_equal "1px", style.("#searchable-confirm .ts-control", "borderTopWidth")
    assert_equal "1px", style.("#searchable-confirm input[name=note]", "borderTopWidth")
    control = page.evaluate_script("document.querySelector('#searchable-confirm .ts-control').getBoundingClientRect().width")
    note = page.evaluate_script("document.querySelector('#searchable-confirm input[name=note]').getBoundingClientRect().width")
    assert_in_delta note, control, 1
  end

  def test_typing_on_a_locked_searchable_select_leaves_no_search_behind
    open_dialog("searchable-confirm")
    assert_selector "#searchable-confirm .ts-wrapper.focus :focus"
    page.execute_script("document.querySelector('#searchable-confirm select').tomselect.lock()")
    find(":focus").send_keys("s")
    page.execute_script("document.querySelector('#searchable-confirm select').tomselect.unlock()")
    assert_no_selector "#searchable-confirm .ts-wrapper.dropdown-active"
    assert_equal "", find("#searchable-confirm .dropdown-input", visible: :all).value
  end

  def test_closing_resets_the_form
    open_dialog("fields-confirm")
    fill_in "Reason", with: "Typed"
    click_button "Cancel"
    find("[data-modal-target='fields-confirm']").click
    assert_equal "", find("#fields-confirm-reason").value
  end

  def test_a_boolean_starts_unchecked_at_its_own_unchecked_value
    checked = lambda do |value|
      view = ActionView::Base.empty
      view.define_singleton_method(:form_authenticity_token) { |*| "token" }
      options = {title: "Notify?", id: "notify", url: "/x", trigger: false, fields: [{name: :notify, as: :boolean, checked_value: "yes", unchecked_value: "no", value: value}]}
      html = Arbre::Context.new({}, view) { confirm_dialog(options) }.to_s
      html[/<input[^>]*type="checkbox"[^>]*>/].include?("checked")
    end
    assert_equal [false, true, false, false], ["no", "yes", "0", nil].map(&checked)
  end

  def render_dialog(**options)
    view = ActionView::Base.empty
    Arbre::Context.new({}, view) { confirm_dialog(options) }.to_s
  end

  def test_fits_a_phone_and_follows_dark_mode
    page.current_window.resize_to(390, 800)
    open_dialog("fields-confirm")
    rect = page.evaluate_script("document.querySelector('#fields-confirm .aat-confirm-panel').getBoundingClientRect().toJSON()")
    assert_operator rect["left"], :>=, 0
    assert_operator rect["right"], :<=, 390
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 390
    light = page.evaluate_script("getComputedStyle(document.querySelector('#fields-confirm .aat-confirm-panel')).backgroundColor")
    page.execute_script("document.documentElement.classList.add('dark')")
    dark = page.evaluate_script("getComputedStyle(document.querySelector('#fields-confirm .aat-confirm-panel')).backgroundColor")
    refute_equal light, dark
  end
end
