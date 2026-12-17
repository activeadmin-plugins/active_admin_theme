# Browser test (headless Chrome): active_admin_theme/date_input shows date and
# datetime inputs as ISO text and still submits what the native inputs sent.
require_relative "page_objects_helper"

class DateInputTest < PageObjectsTestCase
  PAGE = "/admin/date_inputs".freeze

  def sent
    JSON.parse(find("#date-inputs-sent pre").text)
  end

  def native_of(id)
    "##{id} ~ .aat-date-input-native"
  end

  def test_date_and_datetime_inputs_become_iso_text_fields
    visit PAGE
    assert_selector "#event_starts_on[type=text][data-aat-date=date][name='event[starts_on]'][placeholder='YYYY-MM-DD']"
    assert_selector "#event_starts_at[type=text][data-aat-date=datetime-local][placeholder='YYYY-MM-DD HH:MM']"
    assert_equal "2026-09-12", find_field("Starts on").value
    assert_equal "2026-09-12 10:30", find_field("Starts at").value
    assert_selector "#{native_of('event_starts_on')}[type=date][aria-hidden=true][tabindex='-1']:not([name])", visible: :all
    assert_selector "#{native_of('event_ends_on')}[min='2026-01-01'][max='2026-12-31']", visible: :all
    assert_selector "#event_starts_on ~ .aat-date-input-button[tabindex='-1'][aria-label='Choose a date']"
  end

  def test_page_object_reads_the_value_and_the_limits
    visit PAGE
    ends_on = Theme::DateInput.find_in(find("#event_ends_on_input"))
    assert_equal "date", ends_on.type
    assert_equal ["2026-01-01", "2026-12-31"], [ends_on.min, ends_on.max]
    assert_equal "1", ends_on.step
    ends_on.fill(Date.new(2027, 1, 5))
    assert_equal "2027-01-05", ends_on.value
    find("#date-inputs input[type=submit]").click
    assert ends_on.invalid?
    refute_nil ends_on.validation_message

    starts_at = Theme::DateInput.of(find("#event_starts_at"))
    assert starts_at.datetime?
    assert_equal "2026-09-12 10:30", starts_at.value
    assert_equal "1", starts_at.step
    assert_nil starts_at.min
    assert_nil Theme::DateInput.find_in(find("#event_starts_on_input")).validation_message
  end

  def test_page_object_selectors_find_the_upgraded_and_native_fields
    visit PAGE
    assert_equal %w[event_starts_on event_ends_on event_native_on], all(:active_admin, :date_input).map { |el| el[:id] }
    assert_equal %w[event_starts_at], all(:active_admin, :datetime_input).map { |el| el[:id] }
  end

  def test_an_input_with_data_aat_native_date_stays_native
    visit PAGE
    assert_selector "#event_native_on[type=date]:not([data-aat-date])"
    assert_no_selector "#event_native_on ~ .aat-date-input-button"
  end

  def test_a_picked_date_shows_as_iso_text_and_fires_change
    visit PAGE
    page.execute_script(<<~JS)
      window.changes = []
      window.inputs = 0
      const input = document.getElementById("event_starts_at")
      input.addEventListener("change", () => window.changes.push(input.value))
      input.addEventListener("input", () => window.inputs++)
      const native = input.parentElement.querySelector(".aat-date-input-native")
      native.value = "2026-10-05T08:15"
      native.dispatchEvent(new Event("change", { bubbles: true }))
    JS
    assert_equal "2026-10-05 08:15", find_field("Starts at").value
    assert_equal ["2026-10-05 08:15"], page.evaluate_script("window.changes")
    assert_equal 0, page.evaluate_script("window.inputs")
  end

  def test_alt_down_opens_the_picker_and_the_helper_has_no_form
    visit PAGE
    page.execute_script(<<~JS)
      window.picked = 0
      document.querySelector("#event_starts_on ~ .aat-date-input-native").showPicker = () => window.picked++
    JS
    find_field("Starts on").send_keys([:alt, :down])
    assert_equal 1, page.evaluate_script("window.picked")
    assert page.evaluate_script("document.querySelector('#event_starts_on ~ .aat-date-input-native').form === null")
    assert_nil find_field("Starts on")[:inputmode]
  end

  def test_repeated_datetime_keys_keep_their_order
    visit PAGE
    entries = page.evaluate_script(<<~JS)
      (() => {
        const form = Object.assign(document.createElement("form"), { id: "rows" })
        form.innerHTML = `
          <input name="events[][name]" value="a"><input type="datetime-local" name="events[][starts_at]" value="2026-01-01T09:00">
          <input name="events[][name]" value="b"><input type="datetime-local" name="events[][starts_at]" value="2026-01-02T10:00">`
        document.body.append(form)
        return form
      })()
    JS
    assert_selector "#rows input[data-aat-date=datetime-local]", count: 2
    pairs = page.evaluate_script("Array.from(new FormData(arguments[0]).entries())", entries)
    assert_equal [["events[][name]", "a"], ["events[][starts_at]", "2026-01-01T09:00"], ["events[][name]", "b"], ["events[][starts_at]", "2026-01-02T10:00"]], pairs
  end

  def test_a_datetime_outside_the_form_with_a_form_attribute_is_sent_with_a_t
    visit PAGE
    page.execute_script(<<~JS)
      const input = Object.assign(document.createElement("input"), { type: "datetime-local", name: "event[outside_at]", id: "outside_at", value: "2026-03-04T05:06" })
      input.setAttribute("form", "date-inputs")
      document.body.append(input)
    JS
    assert_selector "#outside_at[data-aat-date=datetime-local]"
    click_button "Send"
    assert_equal "2026-03-04T05:06", sent["outside_at"]
  end

  def test_seconds_follow_the_step
    visit PAGE
    page.execute_script(<<~JS)
      const input = Object.assign(document.createElement("input"), { type: "datetime-local", name: "event[minute_at]", id: "minute_at" })
      document.querySelector("#date-inputs fieldset.inputs").append(input)
    JS
    assert_selector "#minute_at[data-aat-date=datetime-local]:not([step])"
    assert_equal "1", find("#event_starts_at")[:step]
    fill_in "Starts at", with: "2026-12-15 14:23:07"
    find("#minute_at").set("2026-12-15 14:23:07")
    click_button "Send"
    assert_selector "#minute_at[aria-invalid=true]"
    assert_no_selector "#event_starts_at[aria-invalid]"
    assert_selector "#date-inputs-sent pre", exact_text: "nothing sent"

    find("#minute_at").set("2026-12-15 14:23:00")
    click_button "Send"
    assert_equal "2026-12-15T14:23:07", sent["starts_at"]
    assert_equal "2026-12-15T14:23", sent["minute_at"]
  end

  def test_seconds_in_the_default_value_stay_valid
    visit PAGE
    page.execute_script(<<~JS)
      const input = Object.assign(document.createElement("input"), { type: "datetime-local", name: "event[exact_at]", id: "exact_at" })
      input.setAttribute("value", "2026-09-12T10:30:45")
      document.querySelector("#date-inputs fieldset.inputs").append(input)
    JS
    assert_equal "2026-09-12 10:30:45", find("#exact_at").value
    click_button "Send"
    assert_equal "2026-09-12T10:30:45", sent["exact_at"]
  end

  def test_typed_text_reaches_the_picker
    visit PAGE
    fill_in "Ends on", with: "2026-03-04"
    assert_equal "2026-03-04", find(native_of("event_ends_on"), visible: :all).value
    find("#event_ends_on ~ .aat-date-input-button").click
    assert_equal "2026-03-04", find(native_of("event_ends_on"), visible: :all).value
  end

  def test_submits_a_date_as_is_and_a_datetime_with_a_t
    visit PAGE
    fill_in "Ends on", with: "2026-10-01"
    fill_in "Starts at", with: "2026-11-02 23:45"
    click_button "Send"
    assert_selector "#date-inputs-sent pre", text: "ends_on"
    assert_equal({"starts_on" => "2026-09-12", "ends_on" => "2026-10-01", "starts_at" => "2026-11-02T23:45", "native_on" => ""}, sent)
    assert_equal "2026-11-02 23:45", find_field("Starts at").value
  end

  def test_an_invalid_date_is_kept_marked_and_blocks_the_submit
    visit PAGE
    fill_in "Ends on", with: "2026-02-30"
    find("#event_starts_on").click
    assert_selector "#event_ends_on[aria-invalid=true]"
    click_button "Send"
    assert_selector "#date-inputs-sent pre", exact_text: "nothing sent"
    assert_equal "2026-02-30", find_field("Ends on").value
    assert_equal "Enter the date as YYYY-MM-DD", page.evaluate_script("document.getElementById('event_ends_on').validationMessage")

    fill_in "Ends on", with: "2026-02-28"
    assert_no_selector "#event_ends_on[aria-invalid]"
    click_button "Send"
    assert_equal "2026-02-28", sent["ends_on"]
  end

  def test_whitespace_is_no_date
    visit PAGE
    fill_in "Ends on", with: "   "
    click_button "Send"
    assert_selector "#event_ends_on[aria-invalid=true]"
    assert_selector "#date-inputs-sent pre", exact_text: "nothing sent"
  end

  def test_clearing_an_out_of_range_date_lets_the_form_submit
    visit PAGE
    fill_in "Ends on", with: "2025-12-31"
    click_button "Send"
    assert_selector "#event_ends_on[aria-invalid=true]"
    fill_in "Ends on", with: ""
    assert_equal "", find(native_of("event_ends_on"), visible: :all).value
    click_button "Send"
    assert_equal "", sent["ends_on"]
  end

  def test_a_disabled_or_readonly_field_does_not_block_the_submit
    visit PAGE
    page.execute_script(<<~JS)
      const fieldset = document.querySelector("#date-inputs fieldset.inputs")
      ;[["old_on", "disabled"], ["kept_on", "readOnly"]].forEach(([id, flag]) => {
        const input = Object.assign(document.createElement("input"), { type: "date", name: `event[${id}]`, id, min: "2026-01-01", [flag]: true })
        input.setAttribute("value", "2025-01-01")
        fieldset.append(input)
      })
    JS
    assert_selector "#kept_on[data-aat-date=date]"
    click_button "Send"
    assert_equal "2025-01-01", sent["kept_on"]
    refute sent.key?("old_on")
  end

  def test_a_date_outside_min_and_max_blocks_the_submit
    visit PAGE
    fill_in "Ends on", with: "2025-12-31"
    click_button "Send"
    assert_selector "#event_ends_on[aria-invalid=true]"
    assert_selector "#date-inputs-sent pre", exact_text: "nothing sent"
    refute_empty page.evaluate_script("document.getElementById('event_ends_on').validationMessage")
  end

  def test_an_invalid_datetime_blocks_the_submit
    visit PAGE
    fill_in "Starts at", with: "2026-09-12 25:00"
    click_button "Send"
    assert_selector "#event_starts_at[aria-invalid=true]"
    assert_equal "Enter the date and time as YYYY-MM-DD HH:MM", page.evaluate_script("document.getElementById('event_starts_at').validationMessage")
  end

  def test_a_reset_puts_back_the_iso_default
    visit PAGE
    fill_in "Starts at", with: "2026-01-01 00:00"
    page.execute_script("document.getElementById('date-inputs').reset()")
    assert_equal "2026-09-12 10:30", find_field("Starts at").value
  end

  def test_a_field_added_later_is_upgraded
    visit PAGE
    page.execute_script(<<~JS)
      const input = Object.assign(document.createElement("input"), { type: "date", name: "event[added_on]", id: "added_on", value: "2026-05-06" })
      document.querySelector("#date-inputs fieldset.inputs").append(input)
    JS
    assert_selector "#added_on[type=text][data-aat-date=date]"
    assert_equal "2026-05-06", find("#added_on").value
    assert_selector "#added_on ~ .aat-date-input-native[type=date]", visible: :all, count: 1
  end

  def test_the_date_range_filter_page_object_sets_and_reads_iso_dates
    index = Pages::CustomerIndex.new
    index.load
    filter = index.filters.filter(:created_at)
    filter.set(Date.new(2026, 1, 1), "2099-12-31")
    index.filters.submit
    assert index.table.has_rows?(count: 30)
    assert index.filters.filter(:created_at).has_range?("2026-01-01", Date.new(2099, 12, 31))
    assert_includes URI.decode_www_form_component(page.current_url), "q[created_at_gteq]=2026-01-01"
    assert_selector "input[name='q[created_at_gteq]'][type=text][data-aat-date=date]"
  end
end
