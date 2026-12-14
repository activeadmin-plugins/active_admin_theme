# Browser test (headless Chrome): ActiveAdmin 3's `batch_action form:` opens a
# confirm dialog that ActiveAdmin 4's batch script submits, through the page objects.
require_relative "page_objects_helper"

class BatchActionFormTest < PageObjectsTestCase
  class BatchFormIndex < ActiveAdminPageObjects::Page
    set_url "/admin/batch_form_orders{?query*}"

    section :table, ActiveAdminPageObjects::Table
    section :batch_actions, ActiveAdminPageObjects::BatchActions
  end

  def index
    @index ||= BatchFormIndex.new.tap(&:load)
  end

  def select_two
    boxes = all(".batch-actions-resource-selection", minimum: 2).first(2)
    boxes.each(&:check)
    boxes.map(&:value).map(&:to_i).sort.join(",")
  end

  def test_the_menu_item_opens_a_dialog_instead_of_a_confirm
    index
    item = find("[data-action='flag']", visible: :all)
    assert_nil item[:"data-confirm"]
    assert_equal "batch-action-form-flag", item[:"data-modal-target"]
    select_two
    dialog = index.batch_actions.form_dialog(:flag)
    # The confirm: text is the only title; without one, the dialog has the item's label.
    assert_equal "Flag the selected orders?", dialog.title
    assert_no_selector "#batch-action-form-flag .aat-confirm-message", visible: :all
    assert_selector "#batch-action-form-set_status .aat-confirm-title", exact_text: "Set Status Selected", visible: :all
    assert_equal ["Reason", "Notes", "Items", "Due on", "Notify buyer", "Kind"], dialog.field_labels
    assert_equal ["Fraud", "Other"], dialog.field("Kind").all("option").map(&:text)
    assert_equal "fraud", dialog.field("Kind").value
    assert_equal "date", dialog.field("Due on")["data-aat-date"]
    assert_equal "number", dialog.field("Items")[:type]
  end

  # Scopes beside the button shrink the menu's parent to the button.
  def test_opening_a_dialog_closes_the_batch_actions_menu
    index
    select_two
    find(".batch-actions-dropdown-toggle").click
    assert_selector "#batch-action-menu", visible: :visible
    find("[data-action='flag']").click
    assert_selector "#batch-action-form-flag.flex", visible: :all
    assert_selector "#batch-action-menu", visible: :hidden
  end

  # More fields than the window holds: the body scrolls, the buttons stay in
  # view, and the form marks the edges that have fields past them.
  def test_a_long_dialog_scrolls_its_body_and_marks_its_edges
    page.current_window.resize_to(1280, 700)
    index
    select_two
    index.batch_actions.form_dialog(:survey)
    form = find("#batch-action-form-survey form")
    state = -> {
      page.evaluate_script(<<~JS)
        (() => {
          const panel = document.querySelector("#batch-action-form-survey .aat-confirm-panel").getBoundingClientRect()
          const body = document.querySelector("#batch-action-form-survey .aat-confirm-body")
          const hit = [...document.querySelectorAll("#batch-action-form-survey :is(.aat-confirm-submit, .aat-confirm-cancel)")].map((el) => {
            const box = el.getBoundingClientRect()
            return el === document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
          })
          return {fits: panel.top >= 0 && panel.bottom <= innerHeight, scrolls: body.scrollHeight > body.clientHeight, hit}
        })()
      JS
    }
    assert_equal({"fits" => true, "scrolls" => true, "hit" => [true, true]}, state.call)
    assert form.matches_css?("[data-aat-more-below]:not([data-aat-more-above])")

    page.execute_script("const b = document.querySelector('#batch-action-form-survey .aat-confirm-body'); b.scrollTop = b.scrollHeight")
    assert_selector "#batch-action-form-survey form[data-aat-more-above]:not([data-aat-more-below])"
    page.execute_script("document.querySelector('#batch-action-form-survey .aat-confirm-body').scrollTop = 100")
    assert_selector "#batch-action-form-survey form[data-aat-more-above][data-aat-more-below]"
  end

  def test_a_short_dialog_marks_no_edges
    index
    select_two
    index.batch_actions.form_dialog(:flag)
    assert_selector "#batch-action-form-flag form:not([data-aat-more-above]):not([data-aat-more-below])"
  end

  def panel_width(action)
    page.evaluate_script("document.querySelector('#batch-action-form-#{action} .aat-confirm-panel').getBoundingClientRect().width").round
  end

  # The default stays 28rem; dialog: :fit grows to its widest field, up to the
  # window; a class name lands on the panel for the app's own CSS.
  [[1280, {"flag" => 448, "template_min" => 577, "max" => 1256}], [600, {"flag" => 448, "template_min" => 576, "max" => 576}]].each do |width, expected|
    define_method(:"test_dialog_widths_at_#{width}") do
      page.current_window.resize_to(width, 800)
      index
      select_two
      index.batch_actions.form_dialog(:flag)
      assert_equal expected["flag"], panel_width(:flag)
      find("#batch-action-form-flag .aat-confirm-cancel").click

      index.batch_actions.form_dialog(:template)
      assert_selector "#batch-action-form-template .aat-confirm-panel.aat-confirm-panel-fit"
      assert_operator panel_width(:template), :>=, expected["template_min"]
      assert_operator panel_width(:template), :<=, expected["max"]
      find("#batch-action-form-template .aat-confirm-cancel").click

      index.batch_actions.form_dialog(:memo)
      assert_selector "#batch-action-form-memo .aat-confirm-panel.demo-memo-dialog"
    end
  end

  def test_an_unknown_dialog_size_raises
    # BatchAction comes from ActiveAdmin's load, which a browser test that ran first would have done.
    ActiveAdmin.application.load! unless ActiveAdmin.application.loaded?
    action = ActiveAdmin::BatchAction.new(:x, "X", dialog: :huge, form: {"A" => :text}) {}
    error = assert_raises(ArgumentError) { action.dialog_class }
    assert_match ":wide or :fit", error.message
  end

  def test_the_menu_is_as_wide_as_its_items_and_stays_in_the_viewport
    {[1280, "Send Payment Reminder Selected"] => 1, [375, "Send Payment Reminder Selected"] => 1,
     [375, "Send a very long reminder text to the buyers of all the selected orders"] => 2}.each do |(width, label), lines|
      page.current_window.resize_to(width, 600)
      visit "/admin/customers"
      select_two
      page.execute_script("document.querySelector('[data-batch-action-item]').textContent = arguments[0]; window.scrollTo({left: 0, top: 60, behavior: 'instant'})", label)
      find(".batch-actions-dropdown-toggle").click
      assert_selector ".batch-actions-dropdown-menu", visible: :visible
      menu = page.evaluate_script(<<~JS)
        (() => {
          const box = document.querySelector(".batch-actions-dropdown-menu").getBoundingClientRect()
          const link = document.querySelector("[data-batch-action-item]"), b = link.getBoundingClientRect()
          const range = document.createRange()
          range.selectNodeContents(link)
          return [box.left >= 0 && box.right <= document.documentElement.clientWidth, range.getClientRects().length,
            document.elementFromPoint(b.x + b.width / 2, b.y + b.height / 2) === link]
        })()
      JS
      assert_equal [true, lines, true], menu, "#{width} #{label}"
    end
  ensure
    page.current_window.resize_to(1280, 800)
  end

  def test_apply_with_fields_sends_the_inputs_keyed_as_in_active_admin_3
    index
    ids = select_two
    index.batch_actions.apply("Flag Selected", with: {"Reason" => "Spam", "Notes" => "Two lines", "Items" => "3",
                                                     "Due on" => Date.new(2026, 12, 24), "Notify buyer" => true, "Kind" => "Other"})
    inputs = {"Reason" => "Spam", "notes" => "Two lines", "Items" => "3", "Due on" => "2026-12-24", "Notify buyer" => "on", "kind" => "other"}
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "flag #{ids} #{inputs.to_json}"
  end

  def test_an_unticked_checkbox_sends_nothing_and_a_proc_form_runs_in_the_view
    index
    ids = select_two
    index.batch_actions.apply(:set_status, with: {"Status" => "paid"})
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "set_status #{ids} #{{"status" => "paid"}.to_json}"

    visit "/admin/batch_form_orders"
    ids = select_two
    index.batch_actions.apply(:flag, with: {"Reason" => "Spam"})
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "flag #{ids} #{{"Reason" => "Spam", "notes" => "", "Items" => "", "Due on" => "", "kind" => "fraud"}.to_json}"
  end

  def test_a_multiple_select_of_a_partial_dialog_sends_an_array
    index
    ids = select_two
    index.batch_actions.apply("Tag Selected", with: {"Tags" => ["Gift", "Bulk"], "Note" => "Wrap", "Notify" => true})
    # The boolean's hidden "0" and its "1" share a name, and stay one string.
    inputs = {"tags[]" => ["gift", "bulk"], "note" => "Wrap", "notify" => "1"}
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "tag #{ids} #{inputs.to_json}"

    ids = select_two
    index.batch_actions.apply(:tag, with: {"Tags" => "Rush"})
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "tag #{ids} #{{"tags[]" => ["rush"], "note" => "", "notify" => "0"}.to_json}"
  end

  def test_a_form_select_that_a_script_makes_multiple_sends_an_array
    index
    ids = select_two
    page.execute_script("Object.assign(document.querySelector('#batch-action-form-set_status select'), {multiple: true, selectedIndex: -1})")
    index.batch_actions.apply(:set_status, with: {"Status" => ["paid", "shipped"]})
    statuses = Order::STATUSES & ["paid", "shipped"]
    assert_equal 2, statuses.size
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "set_status #{ids} #{{"status" => statuses}.to_json}"
  end

  def test_inputs_an_app_script_wrote_are_kept
    index
    ids = select_two
    page.execute_script(<<~JS)
      document.addEventListener("submit", (event) => {
        if (!event.target.matches("form[data-batch-action-form]")) return
        event.preventDefault()
        event.stopImmediatePropagation()
        document.getElementById("batch_action_inputs").value = '{"own":["a"]}'
        document.getElementById("collection_selection").submit()
      }, true)
    JS
    index.batch_actions.apply(:tag, with: {"Tags" => ["Gift", "Bulk"]})
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "tag #{ids} #{{"own" => ["a"]}.to_json}"
  end

  def test_decimals_nil_options_and_indifferent_inputs
    index
    ids = select_two
    index.batch_actions.apply(:refund, with: {"Amount" => "2.75"})
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "refund #{ids} 2.75 #{{"amount" => "2.75", "reason" => ""}.to_json}"
  end

  def test_the_block_gets_only_the_keys_of_the_form
    index
    ids = select_two
    page.execute_script("document.querySelector('#batch-action-form-set_status form').insertAdjacentHTML('beforeend', '<input type=hidden name=admin value=1>')")
    index.batch_actions.apply(:set_status, with: {"Status" => "paid"})
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "set_status #{ids} #{{"status" => "paid"}.to_json}"
  end

  def test_a_form_select_that_a_script_renames_to_an_array_name_is_kept
    index
    ids = select_two
    page.execute_script("Object.assign(document.querySelector('#batch-action-form-set_status select'), {multiple: true, name: 'status[]', selectedIndex: -1})")
    index.batch_actions.apply(:set_status, with: {"Status" => ["paid", "shipped"]})
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "set_status #{ids} #{{"status[]" => Order::STATUSES & ["paid", "shipped"]}.to_json}"
  end

  def test_cancel_submits_nothing
    index
    select_two
    index.batch_actions.form_dialog(:flag).cancel
    assert_no_selector ".aat-flash"
    assert_equal 2, all(".batch-actions-resource-selection:checked").size
  end

  def test_dialog_fields_take_clicks_on_a_scrolled_index
    page.current_window.resize_to(1000, 600)
    @index = BatchFormIndex.new.tap { |po| po.load(query: {flash: 1}) }
    select_two
    page.execute_script("window.scrollTo({left: 0, top: 150, behavior: 'instant'})")
    index.batch_actions.form_dialog(:flag)
    hits = page.evaluate_script(<<~JS)
      [...document.querySelectorAll("#batch-action-form-flag :is(input:not([type=hidden], .aat-date-input-native), textarea, select, button)")].map((el) => {
        const box = el.getBoundingClientRect()
        const hit = document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
        return el === hit || el.contains(hit) || (el.labels && [...el.labels].some((l) => l.contains(hit))) ? "ok" : `${el.name || el.textContent}: ${hit && hit.className}`
      })
    JS
    assert_equal ["ok"], hits.uniq
  end

  def test_an_unsupported_type_raises
    ActiveAdmin.application.load! # defines ActiveAdmin::BatchAction when this test runs first
    action = ActiveAdmin::BatchAction.new(:bogus, "Bogus", form: {a: :color})
    error = assert_raises(ArgumentError) { ActiveAdminTheme::BatchActionForm::Modal.new(action).send(:fields, action.form_inputs) }
    assert_match(/unsupported input type \{a: :color\}/, error.message)
  end
end
