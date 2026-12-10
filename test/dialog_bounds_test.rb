# Browser test (headless Chrome): every theme dialog stays inside the window,
# with its title and buttons in view, however tall or wide its content is.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class DialogBoundsTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  SIZES = [[1280, 900], [600, 400], [375, 667]].freeze

  def teardown
    Capybara.reset_sessions!
  end

  # The open dialog's panel is inside the window, and its buttons are what a
  # click at their centre reaches.
  def assert_bounded(dialog)
    state = page.evaluate_script(<<~JS, dialog)
      ((selector) => {
        const dialog = document.querySelector(selector)
        const panel = dialog.querySelector(".aat-confirm-panel").getBoundingClientRect()
        const hit = [...dialog.querySelectorAll(".aat-confirm-submit, .aat-confirm-cancel")].map((el) => {
          const box = el.getBoundingClientRect()
          return el === document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
        })
        return {left: panel.left, top: panel.top, right: panel.right, bottom: panel.bottom, width: innerWidth, height: innerHeight, hit}
      })(arguments[0])
    JS
    assert_operator state["left"], :>=, 0, state.inspect
    assert_operator state["top"], :>=, 0, state.inspect
    assert_operator state["right"], :<=, state["width"], state.inspect
    assert_operator state["bottom"], :<=, state["height"], state.inspect
    assert_equal [true, true], state["hit"], state.inspect
  end

  def batch_index(path, rows)
    visit path
    all(".batch-actions-resource-selection", minimum: rows).first(rows).each(&:check)
  end

  def open_batch(action)
    find(".batch-actions-dropdown-toggle").click
    find("[data-action='#{action}']").click
    assert_selector "#batch-action-form-#{action}.flex", visible: :all
    "#batch-action-form-#{action}"
  end

  def loaded(dialog)
    assert_selector "#{dialog} form:is([data-aat-loaded], :has(.aat-batch-form-error)):not([aria-busy])", visible: :all
    dialog
  end

  CASES = {
    "form_many_fields" => -> {
      batch_index("/admin/batch_form_orders", 2)
      open_batch(:survey)
    },
    "form_fit" => -> {
      batch_index("/admin/batch_form_orders", 2)
      open_batch(:template)
    },
    "form_custom_class" => -> {
      batch_index("/admin/batch_form_orders", 2)
      open_batch(:memo)
    },
    "remote_loading" => -> {
      batch_index("/admin/remote_batch_orders", 2)
      page.execute_script(<<~JS)
        const real = window.fetch
        window.fetch = (...args) => new Promise((ok) => setTimeout(() => ok(real(...args)), 5000))
      JS
      dialog = open_batch(:rename)
      assert_selector "#{dialog} .aat-batch-form-loading"
      dialog
    },
    "remote_long_50" => -> {
      batch_index("/admin/remote_batch_orders?per_page=50", 50)
      loaded(open_batch(:rename))
    },
    "remote_error" => -> {
      batch_index("/admin/remote_batch_orders", 2)
      loaded(open_batch(:broken))
    },
    "remote_wide" => -> {
      batch_index("/admin/remote_batch_orders?per_page=50", 30)
      loaded(open_batch(:reprice))
    },
    "confirm_dialog_long_body" => -> {
      visit "/admin/confirm_dialog"
      find("[data-modal-target='plain-confirm']").click
      assert_selector "#plain-confirm", visible: :visible
      page.execute_script("document.querySelector('#plain-confirm .aat-confirm-body').insertAdjacentHTML('beforeend', '<p>Line</p>'.repeat(80))")
      "#plain-confirm"
    },
    "styled_confirm_long_text" => -> {
      visit "/admin/styled_confirm"
      page.execute_script(<<~JS)
        const link = document.createElement("a")
        link.href = "#"
        link.id = "long-confirm"
        link.textContent = "Long"
        link.dataset.confirm = Array.from({length: 80}, (_, i) => `Line ${i + 1}`).join("\\n")
        document.querySelector("main, body").append(link)
      JS
      find("#long-confirm").click
      assert_selector ".aat-confirm-modal [data-aat-styled-confirm]", visible: :visible
      ".aat-confirm-modal:has([data-aat-styled-confirm])"
    },
    "modal_dialog_many_inputs" => -> {
      visit "/admin/confirm_dialog"
      inputs = (1..30).to_h { |n| ["Field #{n}", :text] }
      page.execute_script("window.ActiveAdmin.ModalDialog('Many', JSON.parse(arguments[0]), () => {})", inputs.to_json)
      assert_selector ".aat-confirm-modal [data-aat-modal-dialog]", visible: :visible
      ".aat-confirm-modal:has([data-aat-modal-dialog])"
    }
  }.freeze

  SIZES.each do |width, height|
    CASES.each do |name, open|
      define_method(:"test_#{name}_at_#{width}x#{height}") do
        page.current_window.resize_to(width, height)
        assert_bounded(instance_exec(&open))
      end
    end
  end

  # A long body scrolls under the title and over the buttons, and says so.
  def test_a_long_body_marks_the_edge_with_more_content
    page.current_window.resize_to(375, 667)
    dialog = instance_exec(&CASES["form_many_fields"])
    assert_selector "#{dialog} form[data-aat-more-below]:not([data-aat-more-above])"
    page.execute_script("const b = document.querySelector('#{dialog} .aat-confirm-body'); b.scrollTop = b.scrollHeight")
    assert_selector "#{dialog} form[data-aat-more-above]:not([data-aat-more-below])"
  end
end
