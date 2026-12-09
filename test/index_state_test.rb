# Browser test (headless Chrome): remembered index state
# (active_admin_theme/index_state) and the storage it writes to.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class IndexStateTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  INDEX = "/admin/remembered_orders".freeze
  STATE = "q%5Bstatus_eq%5D=paid&order=id_asc&scope=paid&per_page=30".freeze

  def setup
    page.current_window.resize_to(1280, 900)
  end

  def teardown
    Capybara.reset_sessions!
  end

  def query
    URI.parse(page.current_url).query.to_s
  end

  def visit_index(search = nil)
    visit(search ? "#{INDEX}?#{search}" : INDEX)
    assert_selector "[data-aat-remember-state]"
  end

  def test_a_bare_visit_restores_the_saved_state
    visit_index(STATE)
    visit_index
    assert_equal STATE, query
    assert_selector ".scopes .index-button-selected", text: "Paid"
    assert_selector ".pagination-per-page option[selected]", text: "30", visible: :all
  end

  def test_off_by_default
    visit "/admin/customers?order=id_asc"
    assert_selector "[data-aat-page]"
    assert_no_selector "[data-aat-remember-state]"
    visit "/admin/customers"
    assert_equal "", query
  end

  def test_clear_filters_clears_the_saved_filters
    visit_index("q%5Bstatus_eq%5D=paid&order=id_asc")
    click_link "Clear Filters"
    assert_equal "order=id_asc", query
    visit_index
    assert_equal "order=id_asc", query

    visit_index("q%5Bstatus_eq%5D=paid")
    click_link "Clear Filters"
    assert_equal "", query
    visit_index
    assert_equal "", query
  end

  def test_a_page_with_flash_messages_keeps_them
    visit_index(STATE)
    visit "#{INDEX}/ping"
    assert_selector ".aat-flash[data-flash=notice]", text: "Pinged"
    assert_equal "", query
    visit_index
    assert_equal STATE, query
  end

  def test_clear_filters_waits_for_a_slow_app_storage
    page.driver.browser.page.command("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      window.ActiveAdminTheme = { storage: {
        get: async (key) => sessionStorage.getItem(`app:${key}`),
        set: (key, value) => new Promise((done) => setTimeout(() => { sessionStorage.setItem(`app:${key}`, value); done() }, 300)),
        remove: (key) => new Promise((done) => setTimeout(() => { sessionStorage.removeItem(`app:${key}`); done() }, 300))
      } }
    JS
    saved = -> { page.evaluate_script("sessionStorage.getItem('app:aat:index:#{INDEX}')") }
    wait_for = lambda do |value|
      deadline = Time.now + 3
      sleep 0.1 until saved.call == value || Time.now > deadline
    end
    visit_index("q%5Bstatus_eq%5D=paid")
    wait_for.call("q%5Bstatus_eq%5D=paid")
    assert_equal "q%5Bstatus_eq%5D=paid", saved.call
    click_link "Clear Filters"
    # Without the wait, the reload drops the pending write and the bare index restores the filter.
    wait_for.call(nil)
    assert_nil saved.call
    assert_selector "[data-aat-remember-state]"
    assert_equal "", query
  end

  def test_an_app_storage_replaces_local_storage
    page.driver.browser.page.command("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      const log = (entry) => sessionStorage.setItem("log", JSON.stringify([...JSON.parse(sessionStorage.getItem("log") || "[]"), entry]))
      window.ActiveAdminTheme = { storage: {
        get: async (key) => { log(["get", key]); return sessionStorage.getItem(`app:${key}`) },
        set: async (key, value) => { log(["set", key, value]); sessionStorage.setItem(`app:${key}`, value) },
        remove: async (key) => { log(["remove", key]); sessionStorage.removeItem(`app:${key}`) }
      } }
    JS
    visit_index(STATE)
    visit_index
    assert_equal STATE, query
    assert_nil page.evaluate_script("localStorage.getItem('aat:index:#{INDEX}')")
    log = page.evaluate_script("JSON.parse(sessionStorage.getItem('log'))")
    assert_includes log, ["set", "aat:index:#{INDEX}", STATE]
    assert_includes log, ["get", "aat:index:#{INDEX}"]
  end
end
