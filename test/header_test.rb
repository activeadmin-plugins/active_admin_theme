# Browser test (headless Chrome): a long top menu wraps into more rows with
# the header actions still in reach, and the site title can be a logo.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class HeaderTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  LOGO = "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='120' height='28'%3E%3Crect width='120' height='28' fill='%23d33'/%3E%3C/svg%3E".freeze

  def setup
    @title_link = ActiveAdminTheme.site_title_link
  end

  def teardown
    ActiveAdminTheme.site_title_image = nil
    ActiveAdminTheme.site_title_link = @title_link
    Capybara.reset_sessions!
  end

  # The many_menu cookie adds 12 top-level items (test/dummy/config/initializers/active_admin.rb).
  def visit_with_many_items(width, path = "/admin/customers")
    page.current_window.resize_to(width, 700)
    visit "/admin"
    page.execute_script("document.cookie = 'many_menu=1; path=/'")
    visit path
    assert_selector "[data-aat-main-menu] li[data-item-id='settings']"
  end

  def hit?(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector(#{selector.to_json})
        const box = el.getBoundingClientRect()
        const hit = document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
        return box.width > 0 && box.right <= document.documentElement.clientWidth && (el === hit || el.contains(hit))
      })()
    JS
  end

  def metrics
    page.evaluate_script(<<~JS)
      (() => {
        const header = document.getElementById("site-header")
        const rows = new Set([...header.querySelectorAll("[data-aat-main-menu] > ul > li")].map((li) => li.getBoundingClientRect().top))
        return {
          rows: rows.size,
          header: header.offsetHeight,
          centers: ["[data-test-site-title]", ".aat-logout"].map((selector) => {
            const box = header.querySelector(selector).getBoundingClientRect()
            return Math.abs(box.y + box.height / 2 - (header.offsetHeight - 1) / 2)
          }),
          variable: getComputedStyle(document.documentElement).getPropertyValue("--aa-header-height").trim(),
          titleBar: document.getElementById("page-header").getBoundingClientRect().top,
          thead: getComputedStyle(document.querySelector(".index-as-table > .data-table th")).top
        }
      })()
    JS
  end

  def assert_wrapped_header(width, rows)
    visit_with_many_items(width)
    m = metrics
    assert_equal rows, m["rows"]
    assert_equal rows * 29 + 11, m["header"]
    assert_operator m["centers"].max, :<=, 1, "the title and the logout link are not centered in the header"
    assert_equal "#{m["header"]}px", m["variable"]
    assert_equal m["header"], m["titleBar"].round
    assert_equal "#{m["header"]}px", m["thead"]
    assert hit?(".aat-logout"), "the logout link is covered or off screen at #{width}px"
    assert hit?(".dark-mode-toggle"), "the theme toggle is covered or off screen at #{width}px"

    settings = find("[data-aat-main-menu] li[data-item-id='settings']")
    first_row = find("[data-aat-main-menu] li[data-item-id='dashboard']")
    assert_operator settings.rect["y"], :>, first_row.rect["y"]
    settings.hover
    assert_selector "#top-menu-settings a", text: "Roles"
    assert hit?("#top-menu-settings a[href$='menu=roles']"), "the Settings dropdown is covered at #{width}px"
    find("#top-menu-settings a", text: "Roles").click
    assert_current_path "/admin?menu=roles"
  end

  def test_a_long_menu_wraps_at_1400px
    assert_wrapped_header(1400, 2)
  end

  def test_a_long_menu_wraps_at_1000px
    assert_wrapped_header(1000, 3)
  end

  def test_a_short_menu_keeps_one_row
    page.current_window.resize_to(1400, 700)
    visit "/admin/customers"
    m = metrics
    assert_equal 1, m["rows"]
    assert_equal 40, m["header"]
    assert_equal "40px", m["variable"]
  end

  def test_the_header_follows_a_window_resize
    visit_with_many_items(1400)
    assert_equal 69, metrics["header"]
    page.current_window.resize_to(2400, 700)
    assert_selector "[data-aat-main-menu]:not([data-aat-wrapped])"
    m = metrics
    assert_equal [1, 40, "40px"], m.values_at("rows", "header", "variable")
    page.current_window.resize_to(1400, 700)
    assert_selector "[data-aat-main-menu][data-aat-wrapped]"
    m = metrics
    assert_equal [2, 69, "69px"], m.values_at("rows", "header", "variable")
  end

  def test_dark_toolbar_buttons_have_the_panel_colors
    visit "/admin/customers"
    page.execute_script("document.documentElement.classList.add('dark')")
    colors = page.evaluate_script(<<~JS)
      [".index-button:not(.index-button-selected)", ".index-button-selected", ".batch-actions-dropdown-toggle:disabled", ".batch-actions-dropdown-menu"]
        .map((selector) => getComputedStyle(document.querySelector(selector)).backgroundColor)
    JS
    assert_equal ["rgb(37, 41, 47)", "rgb(63, 69, 77)", "rgb(37, 41, 47)", "rgb(37, 41, 47)"], colors
  end

  def test_the_site_title_can_be_a_logo
    ActiveAdminTheme.site_title_link = nil
    ActiveAdminTheme.site_title_image = LOGO
    visit "/admin"
    logo = find("[data-test-site-title] > img#site_title_image")
    assert_equal "ActiveAdmin Theme Demo", logo[:alt]
    assert_equal 28, logo.rect["height"].round
    assert_equal "", find("[data-test-site-title]").text

    # The dummy app links the title to the dashboard.
    ActiveAdminTheme.site_title_link = @title_link
    ActiveAdminTheme.site_title_image = -> { LOGO }
    visit "/admin/customers"
    assert_selector "[data-test-site-title] a[href='/admin'] > img[alt='ActiveAdmin Theme Demo']"
  end
end
