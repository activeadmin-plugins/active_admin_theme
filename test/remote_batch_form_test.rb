# Browser test (headless Chrome): `batch_action remote_form:` loads its fields
# from a collection_action when the dialog opens (test/dummy/app/admin/remote_batch_orders.rb).
require_relative "page_objects_helper"
require "rack/test"

class RemoteBatchFormTest < PageObjectsTestCase
  class RemoteIndex < ActiveAdminPageObjects::Page
    set_url "/admin/remote_batch_orders{?query*}"

    section :batch_actions, ActiveAdminPageObjects::BatchActions
  end

  class KeyedIndex < ActiveAdminPageObjects::Page
    set_url "/admin/keyed_batch_orders"

    section :batch_actions, ActiveAdminPageObjects::BatchActions
  end

  class CodeIndex < ActiveAdminPageObjects::Page
    set_url "/admin/remote_batch_codes"

    section :batch_actions, ActiveAdminPageObjects::BatchActions
  end

  def notice
    find(".aat-flash[data-flash=notice]").text
  end

  # Ticks the rows whose checkbox values are +keys+ and returns them.
  def tick(*keys)
    keys.each { |key| find(".batch-actions-resource-selection[value='#{key}']").check }
    keys
  end

  def orders(status, count)
    Order.where(status: status).order(id: :desc).limit(count).map { |order| order.id.to_s }
  end

  def test_the_dialog_loads_fields_for_the_selection_and_the_block_gets_them
    index = RemoteIndex.new.tap { |page| page.load(query: {"q[status_eq]" => "new"}) }
    ids = tick(*orders("new", 2))
    dialog = index.batch_actions.form_dialog(:set_status)
    assert_equal "Set status", dialog.title
    assert_equal %w[paid shipped], dialog.field("Status").all("option").map(&:text)
    assert_equal "batch_action_inputs[status]", dialog.field("Status")[:name]
    dialog.fill("Status" => "shipped", "Note" => "Late")
    dialog.confirm
    inputs = {"status" => "shipped", "note" => "Late"}
    assert_equal "set_status #{ids.sort.join(",")} #{inputs.to_json} shipped", notice
  end

  def test_a_loaded_searchable_select_gets_the_focus_on_its_control_closed
    index = RemoteIndex.new.tap(&:load)
    tick(*orders("new", 1))
    index.batch_actions.form_dialog(:assign)
    assert_selector ".aat-confirm-modal .ts-wrapper.focus :focus"
    assert_no_selector ".aat-confirm-modal .ts-wrapper.dropdown-active"
    find(":focus").send_keys("s")
    assert_selector ".aat-confirm-modal .ts-wrapper.dropdown-active"
    # The search runs after Tom Select's refresh throttle.
    assert_selector ".aat-confirm-modal .ts-dropdown .option", count: 1, text: "shipped"
    assert_equal "new", find(".aat-confirm-modal select", visible: :all).value
    find(":focus").send_keys(:enter)
    assert_equal "shipped", find(".aat-confirm-modal select", visible: :all).value
  end

  def test_opening_a_remote_dialog_closes_the_batch_actions_menu
    index = RemoteIndex.new.tap(&:load)
    tick(*orders("new", 1))
    index.batch_actions.form_dialog(:set_status)
    assert_selector "#batch-action-menu", visible: :hidden
  end

  def test_a_422_shows_its_message_and_keeps_ok_disabled
    index = RemoteIndex.new.tap(&:load)
    tick(*orders("new", 1), *orders("paid", 1))
    dialog = index.batch_actions.form_dialog(:set_status)
    assert_equal "Pick orders of one status.", dialog.error
    assert_selector "#batch-action-form-set_status .aat-batch-form-error[role=alert]"
    assert_selector "#batch-action-form-set_status .aat-confirm-submit:disabled"
    assert_no_selector "#batch-action-form-set_status [data-aat-batch-form-fields]"
  end

  def test_each_open_loads_the_selection_of_that_time
    index = RemoteIndex.new.tap(&:load)
    first = tick(*orders("new", 1))
    dialog = index.batch_actions.form_dialog(:set_status)
    assert_equal %w[paid shipped], dialog.field("Status").all("option").map(&:text)
    dialog.cancel
    find(".batch-actions-resource-selection[value='#{first[0]}']").uncheck
    tick(*orders("paid", 1))
    dialog = index.batch_actions.form_dialog(:set_status)
    assert_equal %w[new shipped], dialog.field("Status").all("option").map(&:text)
  end

  def test_the_form_action_gets_the_index_query
    index = RemoteIndex.new.tap { |page| page.load(query: {"q[status_eq]" => "new"}) }
    # A paid order is not in the filtered collection, so the form action does not find it.
    paid = Order.find_by(status: "paid")
    tick(*orders("new", 1))
    page.execute_script("document.querySelector('.batch-actions-resource-selection:checked').value = arguments[0]", paid.id.to_s)
    dialog = index.batch_actions.form_dialog(:set_status)
    assert_equal %w[new paid shipped], dialog.field("Status").all("option").map(&:text)
  end

  def test_validation_shows_the_422_message_then_204_runs_the_batch
    index = RemoteIndex.new.tap(&:load)
    new_ids = orders("new", 2)
    paid_id = orders("paid", 1)
    tick(*new_ids, *paid_id)
    dialog = index.batch_actions.form_dialog(:rename)
    rows = (new_ids + paid_id).sort_by { |id| -id.to_i }
    assert_equal rows.map { |id| Order.find(id).status.capitalize }.uniq, all("#batch-action-form-rename .fieldset-title").map(&:text)
    assert_equal "batch_action_inputs[references][#{paid_id[0]}][reference]", find_field("Order #{paid_id[0]}")[:name]
    fill_in "Order #{new_ids[0]}", with: ""
    assert_raises(ActiveAdminTheme::PageObjects::DialogError) { dialog.confirm(validate: false) }
    assert dialog.has_error?("Reference is blank for: #{Order.find(new_ids[0]).reference}")
    assert_selector "#batch-action-form-rename", visible: :visible
    assert_equal "", find_field("Order #{new_ids[0]}").value

    fill_in "Order #{new_ids[0]}", with: "R-1"
    fill_in "Prefix", with: "X"
    check "urgent"
    dialog.confirm
    # JavaScript orders integer-like keys ascending.
    references = rows.sort_by(&:to_i).to_h { |id| [id, {"reference" => (id == new_ids[0]) ? "R-1" : Order.find(id).reference}] }
    inputs = {"prefix" => "X", "tags" => ["", "urgent"], "references" => references}
    assert_equal "rename #{(new_ids + paid_id).sort.join(",")} #{inputs.to_json}", notice
  end

  def test_a_failed_load_offers_retry
    index = RemoteIndex.new.tap(&:load)
    tick(*orders("new", 1))
    dialog = index.batch_actions.form_dialog(:broken)
    assert_equal "The form did not load. Retry", dialog.error
    assert_selector "#batch-action-form-broken .aat-confirm-submit:disabled"
    find("#batch-action-form-broken .aat-batch-form-retry").click
    assert_selector "#batch-action-form-broken .aat-batch-form-error", text: "The form did not load."
  end

  def test_a_composite_key_is_joined_with_the_param_delimiter
    index = CodeIndex.new.tap(&:load)
    keys = tick("262_01", "310_260")
    dialog = index.batch_actions.form_dialog(:rename)
    assert_equal "batch_action_inputs[names][262_01][name]", dialog.field("262-01")[:name]
    dialog.fill("310-260" => "TMO")
    dialog.confirm
    inputs = {"names" => {"262_01" => {"name" => "Telekom"}, "310_260" => {"name" => "TMO"}}}
    assert_equal "rename #{keys.sort.join(",")} #{inputs.to_json}", notice
  end

  def test_an_app_key_and_finder_replace_the_primary_key
    index = KeyedIndex.new.tap(&:load)
    assert_selector ".batch-actions-resource-selection[value='ORD-060']"
    keys = tick("ORD-058", "ORD-060")
    dialog = index.batch_actions.form_dialog(:note)
    # Keys go in the order of the rows on the page.
    assert_equal ["ORD-060", "ORD-058"], all("#batch-action-form-note label.label").map(&:text)
    dialog.fill("ORD-060" => "Last")
    dialog.confirm
    inputs = {"notes" => {"ORD-060" => {"text" => "Last"}, "ORD-058" => {"text" => ""}}}
    assert_equal "note #{keys.sort.join(",")} #{inputs.to_json}", notice
  end

  def test_page_objects_fill_fields_by_input_name
    index = RemoteIndex.new.tap { |page| page.load(query: {"q[status_eq]" => "paid"}) }
    ids = tick(*orders("paid", 2))
    index.batch_actions.apply(:set_status, with: {status: "new", note: "Back"})
    assert_equal "set_status #{ids.sort.join(",")} #{{"status" => "new", "note" => "Back"}.to_json} new", notice
  end

  def test_page_objects_fill_groups_and_records_and_confirm_raises_on_a_422
    index = RemoteIndex.new.tap(&:load)
    new_id = orders("new", 1)[0]
    paid_id = orders("paid", 1)[0]
    tick(new_id, paid_id)
    dialog = index.batch_actions.form_dialog(:rename)
    group = dialog.within_group("Paid")
    assert_equal ["Order #{paid_id}"], group.field_labels
    group.fill([:references, paid_id, :reference] => "")
    error = assert_raises(ActiveAdminTheme::PageObjects::DialogError) { dialog.confirm(validate: false) }
    assert_equal "Reference is blank for: #{Order.find(paid_id).reference}", error.message
    assert_equal error.message, dialog.error

    # The same error again is a new answer, not the old one.
    assert_raises(ActiveAdminTheme::PageObjects::DialogError) { dialog.confirm(validate: false) }
    dialog.within_group("Paid") { |paid| paid.fill([:references, paid_id, :reference] => "P-1") }
    dialog.fill(prefix: "Q", [:references, new_id, :reference] => "N-1")
    dialog.confirm
    references = [new_id, paid_id].sort_by(&:to_i).to_h { |id| [id, {"reference" => (id == new_id) ? "N-1" : "P-1"}] }
    inputs = {"prefix" => "Q", "tags" => [""], "references" => references}
    assert_equal "rename #{[new_id, paid_id].sort.join(",")} #{inputs.to_json}", notice
  end

  # Fields for many records scroll inside the dialog; the title and the buttons stay in view.
  def test_a_long_form_scrolls_its_body_and_keeps_the_buttons_in_view
    page.current_window.resize_to(1280, 700)
    index = RemoteIndex.new.tap { |page| page.load(query: {per_page: 50}) }
    all(".batch-actions-resource-selection", minimum: 50).each(&:check)
    dialog = index.batch_actions.form_dialog(:rename)
    box = <<~JS
      (() => {
        const panel = document.querySelector("#batch-action-form-rename .aat-confirm-panel").getBoundingClientRect()
        const body = document.querySelector("#batch-action-form-rename .aat-confirm-body")
        const hit = [...document.querySelectorAll("#batch-action-form-rename :is(.aat-confirm-submit, .aat-confirm-cancel)")].map((el) => {
          const box = el.getBoundingClientRect()
          return el === document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
        })
        return {top: panel.top, bottom: panel.bottom, height: innerHeight, scrolls: body.scrollHeight > body.clientHeight, scrollTop: body.scrollTop, hit}
      })()
    JS
    state = page.evaluate_script(box)
    assert_equal 50, all("#batch-action-form-rename input[name$='[reference]']").size
    assert_operator state["top"], :>=, 0
    assert_operator state["bottom"], :<=, state["height"]
    assert state["scrolls"], state.inspect
    assert_equal [true, true], state["hit"]

    last = all("#batch-action-form-rename input[name$='[reference]']").last
    last.set("")
    page.execute_script("arguments[0].scrollIntoView()", last)
    assert_raises(ActiveAdminTheme::PageObjects::DialogError) { dialog.confirm(validate: false) }
    assert_equal 0, page.evaluate_script(box)["scrollTop"]
  end

  # dialog: :wide is 64rem, or the window less the modal's padding; a record's
  # fields sit side by side while they fit.
  [[1280, 1024, 3], [600, 576, 2]].each do |width, panel, per_row|
    define_method(:"test_a_wide_dialog_at_#{width}") do
      page.current_window.resize_to(width, 800)
      index = RemoteIndex.new.tap(&:load)
      id = tick(*orders("new", 2)).first
      index.batch_actions.form_dialog(:reprice)
      assert_equal panel, page.evaluate_script("document.querySelector('#batch-action-form-reprice .aat-confirm-panel').getBoundingClientRect().width").round
      tops = %w[reference price status].map { |field| page.evaluate_script("document.getElementById('batch_action_inputs_prices_#{id}_#{field}').getBoundingClientRect().top").round }
      assert_equal per_row, tops.count(tops.first), tops.inspect
    end
  end

  # The dialog of a scrolled index takes clicks on its fields and buttons.
  def test_the_dialog_takes_clicks_on_a_scrolled_index
    page.current_window.resize_to(1280, 600)
    index = RemoteIndex.new.tap(&:load)
    tick(*orders("new", 1), *orders("paid", 1))
    page.execute_script("window.scrollTo(0, 400)")
    index.batch_actions.form_dialog(:rename)
    hits = page.evaluate_script(<<~JS)
      [...document.querySelectorAll("#batch-action-form-rename :is(input[type=text], .aat-confirm-submit, .aat-confirm-cancel)")].map((el) => {
        el.scrollIntoView({block: "center"})
        const box = el.getBoundingClientRect()
        return el === document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
      })
    JS
    assert_operator hits.size, :>=, 4
    assert hits.all?, hits.inspect
  end
end

# The form action's helpers without a browser.
class RemoteBatchFormRequestTest < Minitest::Test
  include Rack::Test::Methods

  def app = Dummy::Application

  def setup
    ActiveAdmin.application.load! unless ActiveAdmin.application.loaded?
    @forgery = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = false
  end

  def teardown
    ActionController::Base.allow_forgery_protection = @forgery
  end

  def test_the_form_action_answers_200_422_and_204
    ids = Order.where(status: "new").order(:id).limit(2).pluck(:id).map(&:to_s)
    post "/admin/remote_batch_orders/rename_form", "collection_selection" => ids
    assert_equal 200, last_response.status
    assert_includes last_response.body, %(<div class="aat-batch-form-fields" data-aat-batch-form-fields data-aat-validate>)
    refute_includes last_response.body, "<form"

    post "/admin/remote_batch_orders/rename_form", "collection_selection" => ids, "batch_action_inputs" => {references: {ids[0] => {reference: "A"}}}.to_json
    assert_equal 422, last_response.status
    assert_equal "Reference is blank for: #{Order.find(ids[1]).reference}", last_response.body

    references = ids.to_h { |id| [id, {reference: "A"}] }
    post "/admin/remote_batch_orders/rename_form", "collection_selection" => ids, "batch_action_inputs" => {references: references}.to_json
    assert_equal 204, last_response.status
  end

  def test_batch_action_records_keep_the_selection_order_and_skip_missing_rows
    controller = Admin::RemoteBatchOrdersController.new
    keys = Order.order(:id).limit(3).pluck(:id).map(&:to_s).reverse + ["999999"]
    controller.params = ActionController::Parameters.new(collection_selection: keys)
    controller.define_singleton_method(:batch_action_collection) { Order.all }
    assert_equal keys.first(3), controller.batch_action_records.map { |order| order.id.to_s }
  end

  def test_a_composite_key_part_with_the_delimiter_is_refused
    error = assert_raises(ArgumentError) { Admin::RemoteBatchCodesController.new.batch_action_key(NetworkCode.new(mcc: "26_2", mnc: "01")) }
    assert_match "override batch_action_key and batch_action_find", error.message
  end

  def test_the_default_finder_splits_composite_keys
    controller = Admin::RemoteBatchCodesController.new
    found = controller.batch_action_find(NetworkCode.all, ["262_01", "310_260", "bad"]).map { |code| controller.batch_action_key(code) }
    assert_equal ["262_01", "310_260"], found.sort
  end

  def test_record_inputs_refuses_a_key_with_brackets
    order = Order.create!(reference: "A[1]", status: "new")
    post "/admin/keyed_batch_orders/note_form", "collection_selection" => ["A[1]"]
    assert_equal 500, last_response.status
    assert_includes last_response.body, "contains [ or ]"
  ensure
    order&.destroy
  end
end
