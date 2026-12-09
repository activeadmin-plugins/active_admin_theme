# Browser test (headless Chrome): data-confirm asks in a dialog with the
# confirm_dialog look (active_admin_theme/styled_confirm), and Capybara's
# accept_confirm and dismiss_confirm answer it (active_admin_theme/capybara).
require_relative "page_objects_helper"

class StyledConfirmTest < PageObjectsTestCase
  PAGE = "/admin/styled_confirm".freeze
  DIALOG = ActiveAdminTheme::CapybaraConfirm::DIALOG

  class BatchIndex < ActiveAdminPageObjects::Page
    set_url "/admin/batch_form_orders{?query*}"

    section :batch_actions, ActiveAdminPageObjects::BatchActions
  end

  def teardown
    ActiveAdminTheme.styled_confirm = nil
    super
  end

  def select_two
    boxes = all(".batch-actions-resource-selection", minimum: 2).first(2)
    boxes.each(&:check)
    boxes.map(&:value).map(&:to_i).sort.join(",")
  end

  def test_a_link_opens_the_dialog_and_confirm_follows_it
    visit PAGE
    click_link "Open it"
    dialog = find(DIALOG)
    assert_equal "Open it?\nIt has two lines.", dialog.find(".aat-confirm-title").text
    assert_equal "Confirm", page.evaluate_script("document.activeElement.textContent")
    assert_current_path PAGE
    dialog.click_button "Confirm"
    assert_text 'GET {"to":"link"}'
  end

  def test_a_link_with_a_method_keeps_it
    visit PAGE
    assert_equal "Delete it?", accept_confirm("Delete") { click_link "Delete it" }
    assert_text "DELETE {}"
  end

  def test_cancel_escape_and_the_backdrop_mean_no
    visit PAGE
    link = find_link("Delete it")
    dismiss = {
      cancel: -> { find(DIALOG).click_button "Cancel" },
      escape: -> { page.driver.browser.keyboard.type(:Escape) },
      backdrop: -> { page.driver.browser.mouse.click(x: 5, y: 600) }
    }
    dismiss.each do |name, action|
      link.click
      assert_selector DIALOG
      action.call
      assert_no_selector DIALOG, visible: :all
      assert_equal "Delete it", page.evaluate_script("document.activeElement.textContent"), name
    end
    assert_current_path PAGE
    # A refused confirmation asks again.
    accept_confirm { link.click }
    assert_text "DELETE {}"
  end

  def test_a_form_sends_the_button_that_submitted_it
    visit PAGE
    accept_confirm("Send the form?") { click_button "Second" }
    assert_text 'GET {"note":"hi","kind":"second"}'
  end

  def test_a_submit_button_sends_its_form
    visit PAGE
    dismiss_confirm("Save it?") { click_button "Save" }
    assert_current_path PAGE
    accept_confirm("Save it?") { click_button "Save" }
    assert_text 'GET {"commit":"Save"}'
  end

  def test_a_remote_checkbox_sends_once_and_keeps_its_state
    visit PAGE
    page.execute_script("window.sent = []; document.addEventListener('ajax:success', (event) => window.sent.push(event.detail[0]))")
    accept_confirm("Switch it?") { check "Remote switch" }
    page.document.synchronize { raise Capybara::ExpectationNotMet if page.evaluate_script("window.sent.length").zero? }
    assert_equal ['GET {"on":"on"}'], page.evaluate_script("window.sent")
    assert find_field("Remote switch").checked?
  end

  # The browser's dialog leaves a refused change in place too.
  def test_a_refused_remote_input_sends_nothing_and_keeps_the_new_value
    states = [true, false].map do |styled|
      ActiveAdminTheme.styled_confirm = styled
      visit PAGE
      page.execute_script("window.sent = 0; document.addEventListener('ajax:send', () => { window.sent += 1 })")
      dismiss_confirm("Switch it?") { check "Remote switch" }
      dismiss_confirm("Resize it?") { find("#confirm-select").select("M") }
      [find("#confirm-change").checked?, find("#confirm-select").value, page.evaluate_script("window.sent")]
    end
    assert_equal [[true, "M", 0]] * 2, states
  end

  def test_formaction_reaches_the_server
    visit PAGE
    accept_confirm("Send the form?") { click_button "Third" }
    assert_text 'other {"note":"hi","kind":"third"}'
    visit PAGE
    accept_confirm("Copy it?") { click_button "Copy" }
    assert_text 'other {"commit":"Copy"}'
  end

  def test_a_new_tab_link_opens_a_new_tab
    visit PAGE
    tab = window_opened_by { accept_confirm("Open a tab?") { click_link "New tab" } }
    within_window(tab) { assert_text 'GET {"to":"tab"}' }
    assert_current_path PAGE
    tab.close
  end

  def test_a_refused_button_with_disable_with_stays_enabled
    visit PAGE
    2.times { dismiss_confirm("Save it?") { click_button "Save" } }
    sleep 0.1 # rails-ujs disables a submitted form's buttons after 13ms
    assert_button "Save", disabled: false
  end

  def double_click(x, y)
    mouse = page.driver.browser.mouse
    mouse.move(x: x, y: y)
    [1, 2].each { |count| mouse.down(count: count).up(count: count) }
  end

  def center(selector)
    page.evaluate_script("(box => [box.x + box.width / 2, box.y + box.height / 2])(document.querySelector(#{selector.to_json}).getBoundingClientRect())")
  end

  def test_the_second_click_of_a_double_click_does_not_answer
    visit PAGE
    click_link "Delete it"
    confirm = center("[data-aat-styled-confirm] .aat-confirm-submit")
    find(DIALOG).click_button "Cancel"
    link = "a[data-method=delete][data-confirm='Delete it?']"

    # Beside the dialog, where a click closes it, then under the Confirm button.
    double_click(*center(link))
    assert_selector DIALOG
    find(DIALOG).click_button "Cancel"
    page.execute_script("Object.assign(document.querySelector(arguments[0]).style, {position: 'fixed', left: `${arguments[1] - 10}px`, top: `${arguments[2] - 5}px`})", link, *confirm)
    sleep 0.6
    double_click(*confirm)
    assert_selector DIALOG
    assert_current_path PAGE
  end

  def test_a_double_click_on_confirm_sends_once_and_clicks_nothing_below
    visit PAGE
    page.execute_script("window.sent = 0; window.below = 0; document.addEventListener('ajax:send', () => { window.sent += 1 })")
    check "Remote switch"
    assert_selector DIALOG
    page.execute_script("document.addEventListener('click', (event) => { if (!event.target.closest('.aat-confirm-modal')) window.below += 1 })")
    double_click(*center("[data-aat-styled-confirm] .aat-confirm-submit"))
    assert_no_selector DIALOG
    assert_equal [1, 0], page.evaluate_script("[window.sent, window.below]")
  end

  def test_enter_held_down_on_a_link_does_not_confirm
    visit PAGE
    click_link "Delete it"
    prevented = page.evaluate_script(<<~JS)
      [true, false].map((repeat) => {
        const event = new KeyboardEvent("keydown", { key: "Enter", repeat, bubbles: true, cancelable: true })
        return !document.activeElement.dispatchEvent(event)
      })
    JS
    assert_equal [true, false], prevented
  end

  def test_a_link_that_left_the_page_does_nothing
    visit PAGE
    accept_confirm do
      click_link "Delete it"
      page.execute_script("[...document.links].find((link) => link.textContent === 'Delete it').remove()")
    end
    assert_current_path PAGE
  end

  def test_a_batch_action_through_the_page_object
    index = BatchIndex.new.tap(&:load)
    ids = select_two
    dismiss_confirm("Archive the selected orders?") { index.batch_actions.click(:archive) }
    assert_no_selector ".aat-flash"
    index.batch_actions.apply("Archive Selected")
    assert_selector ".aat-flash[data-flash=notice]", exact_text: "archive #{ids}"
  end

  def test_the_dialog_takes_clicks_on_a_scrolled_index
    page.current_window.resize_to(1000, 600)
    index = BatchIndex.new.tap { |po| po.load(query: {flash: 1}) }
    select_two
    page.execute_script("window.scrollTo({left: 0, top: 150, behavior: 'instant'})")
    index.batch_actions.click(:archive)
    assert_selector DIALOG
    hits = page.evaluate_script(<<~JS)
      [...document.querySelectorAll("[data-aat-styled-confirm] button")].map((button) => {
        const box = button.getBoundingClientRect()
        return button === document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
      })
    JS
    assert_equal [true, true], hits
  end

  def test_the_capybara_support_works_in_a_scope_and_checks_the_text
    visit PAGE
    within("#confirm-button") { dismiss_confirm(/\ASave/) { click_button "Save" } }
    error = assert_raises(Capybara::ModalNotFound) { accept_confirm("Other text", wait: 0.2) { click_link "Delete it" } }
    assert_match(/Other text.*Delete it\?/, error.message)
    visit PAGE
    assert_raises(Capybara::ModalNotFound) { accept_confirm(wait: 0.2) { find("#confirm-form input").click } }
  end

  def test_a_visit_in_the_block_reaches_the_styled_dialog
    %w[about:blank /admin/styled_confirm/echo].each do |start|
      visit start
      assert_equal "Delete it?", accept_confirm("Delete") { visit(PAGE) && click_link("Delete it") }, start
      assert_text "DELETE {}"
      visit start
      dismiss_confirm { visit(PAGE) && click_link("Delete it") }
      assert_no_selector DIALOG, visible: :all
      assert_current_path PAGE
    end
  end

  def test_a_visit_in_the_block_reaches_the_browser_dialog
    ActiveAdminTheme.styled_confirm = false
    visit "about:blank"
    dismiss_confirm("Delete it?") { visit(PAGE) && click_link("Delete it") }
    assert_current_path PAGE
    visit "about:blank"
    accept_confirm("Delete it?") { visit(PAGE) && click_link("Delete it") }
    assert_text "DELETE {}"
  end

  def test_a_page_without_the_theme_that_leads_to_one_with_it
    visit "/admin/styled_confirm/echo"
    page.execute_script("document.body.innerHTML = `<button onclick=\"if (confirm('Go?')) location = '#{PAGE}'\">Go</button>`")
    dismiss_confirm("Go?") { click_button "Go" }
    assert_current_path "/admin/styled_confirm/echo"
    assert_equal "Go?", accept_confirm { click_button("Go") && assert_current_path(PAGE) }
  end

  def test_window_confirm_stays_native
    visit PAGE
    assert_equal "Own?", accept_confirm(styled: false) { click_button "Own confirm" }
    assert_button "true"
  end

  def test_the_setting_keeps_the_browser_dialog
    ActiveAdminTheme.styled_confirm = false
    visit PAGE
    assert_equal "Delete it?", accept_confirm { click_link "Delete it" }
    assert_text "DELETE {}"
  end
end
