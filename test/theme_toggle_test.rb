# Browser test (headless Chrome): the header toggle cycles auto, light and dark
# on ActiveAdmin's localStorage "theme" key, as theme 3.x did.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class ThemeToggleTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  def setup
    page.current_window.resize_to(1280, 900)
    os_scheme("light")
    visit "/admin/customers"
    page.execute_script("localStorage.removeItem('theme')")
    visit "/admin/customers"
  end

  def teardown
    page.execute_script("localStorage.removeItem('theme')")
    os_scheme("light")
    Capybara.reset_sessions!
  end

  def os_scheme(value)
    page.driver.browser.page.command("Emulation.setEmulatedMedia", features: [{name: "prefers-color-scheme", value: value}])
  end

  def state
    page.evaluate_script(<<~JS)
      (() => {
        const button = document.querySelector(".dark-mode-toggle")
        const icon = [...button.querySelectorAll(".aat-theme-icon")].filter((svg) => getComputedStyle(svg).display !== "none")
        return [button.dataset.aatThemeMode, localStorage.getItem("theme"), document.documentElement.classList.contains("dark"),
          icon.map((svg) => svg.dataset.mode).join(), button.getAttribute("aria-label")]
      })()
    JS
  end

  def dark?(expected)
    page.document.synchronize(2) do
      actual = page.evaluate_script("document.documentElement.classList.contains('dark')")
      raise Capybara::ExpectationNotMet, "html.dark is #{actual}" unless actual == expected
      true
    end
  end

  def click_toggle
    find(".dark-mode-toggle").click
  end

  def test_the_toggle_cycles_auto_light_dark
    assert_equal ["auto", nil, false, "auto"], state.first(4)
    assert_match(/auto/, state.last)
    click_toggle
    assert_equal ["light", "light", false, "light"], state.first(4)
    click_toggle
    assert_equal ["dark", "dark", true, "dark"], state.first(4)
    assert_match(/dark/, state.last)
    click_toggle
    assert_equal ["auto", nil, false, "auto"], state.first(4)
  end

  def test_auto_follows_the_os_live
    os_scheme("dark")
    assert dark?(true)
    os_scheme("light")
    assert dark?(false)
  end

  def test_a_pinned_mode_ignores_the_os_and_survives_a_reload
    click_toggle
    os_scheme("dark")
    refute page.evaluate_script("document.documentElement.classList.contains('dark')")
    visit "/admin/customers"
    assert_equal ["light", "light", false, "light"], state.first(4)
  end

  def test_activeadmin_head_script_reads_the_stored_choice
    page.execute_script("localStorage.setItem('theme', 'dark')")
    visit "/admin/customers"
    assert_equal ["dark", "dark", true, "dark"], state.first(4)
  end
end
