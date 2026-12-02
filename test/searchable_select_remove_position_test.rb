# Browser test (headless Chrome): the remove button of a single searchable
# select sits at the right edge, left of the caret, as select2's did, in
# filters and forms, plain and remote, and keeps clear of a long label.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class SearchableSelectRemovePositionTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  OPTION = ".ts-dropdown-content .option[data-value]:not(.loading-more-results)".freeze

  def setup
    page.current_window.resize_to(1280, 900)
  end

  def teardown
    Capybara.reset_sessions!
  end

  # Boxes of the control, the caret (::after), the remove button and the
  # item label, in CSS pixels.
  def geometry(name)
    page.evaluate_script(<<~JS)
      (() => {
        const wrapper = document.querySelector("select[name='#{name}']").nextElementSibling
        const control = wrapper.querySelector(".ts-control").getBoundingClientRect()
        const caret = getComputedStyle(wrapper.querySelector(".ts-control"), "::after")
        const remove = wrapper.querySelector(".item .remove").getBoundingClientRect()
        const item = wrapper.querySelector(".item")
        const range = document.createRange()
        range.selectNodeContents(item.firstChild)
        const label = item.getBoundingClientRect()
        return {
          controlRight: control.right,
          caretLeft: control.right - parseFloat(caret.right) - parseFloat(caret.width) - 2,
          removeLeft: remove.left, removeRight: remove.right,
          removeMid: (remove.top + remove.bottom) / 2, controlMid: (control.top + control.bottom) / 2,
          labelRight: label.right
        }
      })()
    JS
  end

  def assert_remove_next_to_the_caret(name)
    g = geometry(name)
    assert_operator g["removeRight"], :<=, g["caretLeft"], "the remove button overlaps the caret: #{g}"
    assert_operator g["caretLeft"] - g["removeRight"], :<, 12, "the remove button is not next to the caret: #{g}"
    assert_operator g["labelRight"], :<=, g["removeLeft"], "the label runs under the remove button: #{g}"
    assert_in_delta g["controlMid"], g["removeMid"], 2
  end

  def pick(name, label, search: nil)
    wrapper = find("select[name='#{name}']", visible: :all).find(:xpath, "following-sibling::div[contains(@class, 'ts-wrapper')][1]")
    wrapper.find(".ts-control").click
    wrapper.find(".dropdown-input").send_keys(search) if search
    wrapper.find(OPTION, text: label, match: :first).click
    wrapper.assert_selector ".item", text: label
  end

  def test_in_a_plain_filter_and_after_submit
    visit "/admin/shipments"
    pick("q[carrier_eq]", "Rail")
    assert_remove_next_to_the_caret("q[carrier_eq]")
    click_button "Filter"
    assert_remove_next_to_the_caret("q[carrier_eq]")
  end

  def test_in_a_remote_form_select_with_a_long_label_in_dark_mode
    visit "/admin/shipments/new"
    page.execute_script("document.documentElement.classList.add('dark')")
    pick("shipment[product_id]", "Product 01", search: "Product 01")
    page.execute_script(<<~JS)
      const item = document.querySelector("select[name='shipment[product_id]']").nextElementSibling.querySelector(".item")
      item.firstChild.textContent = "A label long enough to run past the remove button and the caret ".repeat(3)
    JS
    assert_remove_next_to_the_caret("shipment[product_id]")
  end
end
