# Browser test (headless Chrome): the opt-in ActiveAdmin.ModalDialog shim
# (active_admin_theme/modal_dialog) and the cancelable "aat:batch-form:open".
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class ModalDialogTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  INPUTS = {
    "Billing Cycles Count" => :number, "Period" => [["Month", "1m"], ["Year", "1y"]], "Description" => :textarea,
    "Refill Balance" => :checkbox, "Bulk Order" => :checkbox, "Expires On" => :datepicker, "note" => :text
  }.freeze

  def setup
    page.current_window.resize_to(1280, 900)
  end

  def teardown
    Capybara.reset_sessions!
  end

  # Opens the shim from the page and keeps what it reports on window.
  def open_dialog(message, inputs)
    page.execute_script(<<~JS, message, inputs.to_json)
      window.events = []
      document.addEventListener("aat:modal-dialog:before-open", (e) => window.events.push(["before", e.detail.title]))
      document.addEventListener("aat:modal-dialog:open", (e) => window.events.push(["open", e.detail.title, e.detail.form.tagName]))
      window.ActiveAdmin.ModalDialog(arguments[0], JSON.parse(arguments[1]), (values) => { window.result = values })
    JS
    assert_selector ".aat-confirm-modal [data-aat-modal-dialog]", visible: :visible
  end

  def test_a_null_option_sends_an_empty_string_and_a_number_takes_decimals
    visit "/admin/confirm_dialog"
    open_dialog("Refund?", "amount" => :number, "reason" => [["None", nil], ["Damaged", "damaged"]])
    within(".aat-confirm-modal:has([data-aat-modal-dialog])") do
      fill_in "Amount", with: "2.75"
      click_button "Confirm"
    end
    assert_no_selector "[data-aat-modal-dialog]"
    assert_equal({"amount" => "2.75", "reason" => ""}, page.evaluate_script("window.result"))
  end

  def test_a_bare_null_option_is_blank
    visit "/admin/confirm_dialog"
    open_dialog("Refund?", "reason" => [nil, "damaged"])
    assert_equal [["", ""], %w[damaged damaged]], all("[data-aat-modal-dialog] option").map { |option| [option.text, option.value] }
    click_button "Confirm"
    assert_no_selector "[data-aat-modal-dialog]"
    assert_equal({"reason" => ""}, page.evaluate_script("window.result"))
  end

  def test_fields_values_and_events_match_active_admin_3
    visit "/admin/confirm_dialog"
    open_dialog("Complete Order?", INPUTS)
    within(".aat-confirm-modal:has([data-aat-modal-dialog])") do
      assert_equal "Complete Order?", find(".aat-confirm-title").text
      assert_equal ["Billing Cycles Count", "Period", "Description", "Refill Balance", "Bulk Order", "Expires On", "Note"], all("label").map(&:text)
      assert_equal "date", find_field("Expires On")["data-aat-date"]
      assert_equal "Billing Cycles Count", page.evaluate_script("document.activeElement.labels[0].textContent")
      fill_in "Billing Cycles Count", with: "3"
      select "Year", from: "Period"
      fill_in "Description", with: "Two"
      check "Refill Balance"
      find_field("Expires On").set(Date.new(2026, 12, 24))
      click_button "Confirm"
    end
    assert_no_selector "[data-aat-modal-dialog]", visible: :all
    expected = {"Billing Cycles Count" => "3", "Period" => "1y", "Description" => "Two", "Refill Balance" => "on", "Expires On" => "2026-12-24", "note" => ""}
    assert_equal expected, page.evaluate_script("window.result")
    assert_equal [["before", "Complete Order?"], ["open", "Complete Order?", "FORM"]], page.evaluate_script("window.events")
  end

  def test_confirm_only_cancel_escape_and_jquery_events
    visit "/admin/confirm_dialog"
    page.execute_script(<<~JS)
      window.legacy = []
      window.jQuery = (node) => ({ trigger: (name, args) => window.legacy.push([name, node === document.body, typeof args[0]]) })
    JS
    open_dialog("Are you sure?", {})
    assert_equal 0, all("[data-aat-modal-dialog] .aat-confirm-field").size
    assert_equal [["modal_dialog:before_open", true, "object"], ["modal_dialog:after_open", true, "object"]], page.evaluate_script("window.legacy")
    click_button "Cancel"
    assert_no_selector "[data-aat-modal-dialog]", visible: :all
    assert_nil page.evaluate_script("window.result")

    open_dialog("Are you sure?", {})
    find("[data-aat-modal-dialog] .aat-confirm-submit").send_keys(:escape)
    assert_no_selector "[data-aat-modal-dialog]", visible: :all
    assert_no_selector "[modal-backdrop]", visible: :all

    open_dialog("Are you sure?", {})
    click_button "Confirm"
    assert_equal({}, page.evaluate_script("window.result"))
  end

  def test_an_unsupported_type_throws
    visit "/admin/confirm_dialog"
    message = page.evaluate_script("(() => { try { window.ActiveAdmin.ModalDialog('x', {a: 'color'}, () => {}) } catch (e) { return e.message } })()")
    assert_equal "Unsupported input type: {a: color}", message
  end

  def test_dialog_controls_take_clicks_on_a_scrolled_page
    page.current_window.resize_to(1000, 600)
    visit "/admin/menu_orders?flash=1"
    page.execute_script("window.scrollTo({left: 100, top: 150, behavior: 'instant'})")
    open_dialog("Complete Order?", INPUTS)
    hits = page.evaluate_script(<<~JS)
      [...document.querySelectorAll("[data-aat-modal-dialog] :is(input:not(.aat-date-input-native), textarea, select, button)")].map((el) => {
        const box = el.getBoundingClientRect()
        const hit = document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
        return el === hit || el.contains(hit) || [...(el.labels || [])].some((l) => l.contains(hit)) ? "ok" : `${el.name || el.textContent}: ${hit && hit.className}`
      })
    JS
    assert_equal ["ok"], hits.uniq
  end

  def test_a_batch_form_waits_for_a_canceled_open_event
    visit "/admin/batch_form_orders"
    all(".batch-actions-resource-selection", minimum: 2).first(2).each(&:check)
    ids = all(".batch-actions-resource-selection:checked").map(&:value)
    page.execute_script(<<~JS)
      document.addEventListener("aat:batch-form:open", (event) => {
        event.preventDefault()
        window.pending = event.detail
      })
    JS
    find(".batch-actions-dropdown-toggle").click
    find("[data-action='flag']").click
    assert_equal ["flag", ids], page.evaluate_script("[window.pending.action, window.pending.ids]")
    assert_selector "#batch-action-form-flag", visible: :hidden
    page.execute_script("window.pending.open()")
    assert_selector "#batch-action-form-flag", visible: :visible
    assert_equal "Reason", page.evaluate_script("document.activeElement.labels[0].textContent")
  end

  def test_a_late_open_submits_to_its_own_action
    visit "/admin/batch_form_orders"
    all(".batch-actions-resource-selection", minimum: 2).first(2).each(&:check)
    ids = all(".batch-actions-resource-selection:checked").map(&:value)
    page.execute_script(<<~JS)
      document.addEventListener("aat:batch-form:open", (event) => {
        if (event.detail.action !== "flag") return
        event.preventDefault()
        window.pending = event.detail
      })
    JS
    find(".batch-actions-dropdown-toggle").click
    find("[data-action='flag']").click
    find(".batch-actions-dropdown-toggle").click unless has_selector?("[data-action='set_status']", wait: 0.5)
    find("[data-action='set_status']").click
    within("#batch-action-form-set_status") { click_button "Cancel" }
    assert_selector "#batch-action-form-set_status", visible: :hidden
    page.execute_script("window.pending.open()")
    within("#batch-action-form-flag") do
      fill_in "Reason", with: "Late"
      find(".aat-confirm-submit").click
    end
    assert_selector ".aat-flash[data-flash=notice]", text: "flag #{ids.sort.join(",")} {\"Reason\":\"Late\""
  end
end
