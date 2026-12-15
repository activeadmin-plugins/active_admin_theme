# Browser test (headless Chrome): the layout behaves as the visual contract says.
require_relative "capybara_boot"
require "minitest/autorun"
require "capybara/minitest"

class LayoutTest < Minitest::Test
  include Capybara::DSL
  include Capybara::Minitest::Assertions

  def setup
    page.current_window.resize_to(1280, 900)
  end

  def teardown
    Capybara.reset_sessions!
  end

  def test_hovered_top_menu_link_stops_above_the_header_border
    visit "/admin/customers"
    find("#site-header nav a", text: "Demo pages").hover
    header = page.evaluate_script("document.getElementById('site-header').getBoundingClientRect().toJSON()")
    link = page.evaluate_script("[...document.querySelectorAll('#site-header nav > ul > li > a')].find(a => a.textContent.includes('Demo pages')).getBoundingClientRect().toJSON()")
    assert_equal 40, header["height"]
    assert_equal "1px", page.evaluate_script("getComputedStyle(document.getElementById('site-header')).borderBottomWidth")
    assert_operator link["bottom"], :<=, header["bottom"] - 1
  end

  def test_menu_group_opens_and_closes_without_delay
    visit "/admin/customers"
    shown = "getComputedStyle(document.getElementById('top-menu-demo_pages')).display"
    find("#site-header nav a", text: "Demo pages").hover
    assert_equal "block", page.evaluate_script(shown)
    find("#site-header nav a", text: "Customers").hover
    assert_equal "none", page.evaluate_script(shown)
  end

  def test_menu_group_opens_with_the_keyboard
    visit "/admin/customers"
    find("#site-header nav a", text: "Customers").send_keys(:tab)
    assert_selector "#top-menu-demo_pages a", text: "Wide table", visible: :visible
  end

  def test_host_page_banner_shows_below_the_flashes_on_logged_in_pages
    visit "/admin/customers"
    assert_no_selector "#host-banner"
    visit "/admin/customers?banner=1"
    assert_selector "#host-banner", text: "Staging environment"
    header = page.evaluate_script("document.getElementById('page-header').getBoundingClientRect().bottom")
    banner = page.evaluate_script("document.getElementById('host-banner').getBoundingClientRect().top")
    assert_operator banner, :>=, header
    visit "/login_preview?banner=1"
    assert_no_selector "#host-banner"
  end

  def test_desktop_has_top_menu_and_no_drawer
    visit "/admin/customers"
    assert_selector "#site-header nav a", text: "Customers"
    assert_no_selector "#main-menu", visible: :visible
  end

  def test_top_menu_breakpoint_is_768
    page.current_window.resize_to(768, 900)
    visit "/admin/customers"
    assert_selector "#site-header nav a", text: "Customers"
  end

  def test_menu_group_opens_on_hover
    visit "/admin/customers"
    assert_no_selector "#top-menu-demo_pages", visible: :visible
    find("#site-header nav a", text: "Demo pages").hover
    assert_selector "#top-menu-demo_pages a", text: "Wide table", visible: :visible
  end

  def test_nested_submenus_fly_out_on_hover
    visit "/admin/customers"
    find("#site-header nav a", text: "Demo pages").hover
    find("#top-menu-demo_pages a", text: "More demos").hover
    find("#top-menu-demo_pages a", text: "Even more").hover
    find("#top-menu-demo_pages a", text: "Deeper page").click
    assert_text "Fourth menu level."
    assert_selector "#site-header nav > ul > li > a.selected", text: "Demo pages"
  end

  def test_drawer_opens_the_branch_of_the_current_page
    page.current_window.resize_to(390, 800)
    visit "/admin/deeper_page"
    find("#site-header button[data-drawer-show='main-menu']").click
    assert_selector "#main-menu a", text: "Deeper page", visible: :visible
    find("#main-menu [data-item-id='even_more'] > [data-menu-button] button").click
    assert_no_selector "#main-menu a", text: "Deeper page", visible: :visible
  end

  def test_mobile_menu_opens_in_a_drawer
    page.current_window.resize_to(390, 800)
    visit "/admin/customers"
    assert_no_selector "#site-header nav a", text: "Customers"
    find("#site-header button[data-drawer-show='main-menu']").click
    assert_selector "#main-menu a", text: "Customers", visible: :visible
  end

  def test_filters_sit_left_of_the_table_on_desktop_and_above_on_mobile
    visit "/admin/customers"
    filters = page.evaluate_script("document.querySelector('[data-aat-sidebar]').getBoundingClientRect().toJSON()")
    table = page.evaluate_script("document.querySelector('table.data-table').getBoundingClientRect().toJSON()")
    assert_operator filters["right"], :<=, table["left"]

    page.current_window.resize_to(390, 800)
    visit "/admin/customers"
    filters = page.evaluate_script("document.querySelector('[data-aat-sidebar]').getBoundingClientRect().toJSON()")
    table = page.evaluate_script("document.querySelector('table.data-table').getBoundingClientRect().toJSON()")
    assert_operator filters["bottom"], :<=, table["top"]
  end

  def test_filters_collapse_and_the_table_takes_the_width
    visit "/admin/customers"
    before = page.evaluate_script("document.querySelector('.paginated-collection').getBoundingClientRect().width")
    find("[data-aat-sidebar-toggle]").click
    assert_no_selector "[data-aat-sidebar]", visible: :visible
    after = page.evaluate_script("document.querySelector('.paginated-collection').getBoundingClientRect().width")
    assert_operator after, :>, before
    assert_in_delta 1280 - 32, after, 1
    find("[data-aat-sidebar-toggle]").click
    assert_selector "[data-aat-sidebar]", visible: :visible
  end

  def test_long_values_wrap_in_the_sidebar_and_scroll_in_the_main_column
    visit "/admin/long_sidebar"
    scrolls = ->(scope) { page.evaluate_script("[...document.querySelectorAll('#{scope} .attributes-table td')].some((td) => td.scrollWidth > td.clientWidth)") }
    refute scrolls.("[data-aat-sidebar]")
    assert scrolls.("[data-aat-page]")
  end

  def test_breadcrumb_links_of_a_block_look_like_the_generated_ones
    style = "[...new Set([...document.querySelectorAll('nav[aria-label=breadcrumb] a')].map((a) => getComputedStyle(a).color + getComputedStyle(a).textDecorationLine))]"
    visit "/admin/customers/1"
    generated = page.evaluate_script(style)
    visit "/admin/long_sidebar"
    assert_equal generated, page.evaluate_script(style)
  end

  def test_sidebar_tab_sits_against_the_sidebar_with_a_gap_before_the_page
    %w[/admin/customers /admin/customers/1 /admin/quiet_orders/1/edit].each do |path|
      visit path
      sidebar = page.evaluate_script("document.querySelector('[data-aat-sidebar]').getBoundingClientRect().toJSON()")
      tab = page.evaluate_script("document.querySelector('[data-aat-sidebar-toggle]').getBoundingClientRect().toJSON()")
      main = page.evaluate_script("document.querySelector('[data-aat-sidebar-toggle]').parentElement.getBoundingClientRect().toJSON()")
      assert_in_delta sidebar["right"], tab["left"], 1, path
      assert_operator main["left"] - tab["right"], :>=, 12, path

      find("[data-aat-sidebar-toggle]").click
      tab = page.evaluate_script("document.querySelector('[data-aat-sidebar-toggle]').getBoundingClientRect().toJSON()")
      assert_operator tab["left"], :>=, 0, path
      find("[data-aat-sidebar-toggle]").click
    end
  end

  def test_wide_index_table_scrolls_the_page_and_the_bars_stay
    page.current_window.resize_to(1100, 800)
    visit "/admin/customers"
    width = page.evaluate_script("document.documentElement.clientWidth")
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :>, width + 100
    assert_equal 0, page.evaluate_script("(w => w.scrollWidth - w.clientWidth)(document.querySelector('.index-as-table'))")

    page.execute_script("window.scrollTo(100000, 0)")
    assert_operator page.evaluate_script("window.scrollX"), :>, 100
    %w[#site-header #page-header [data-aat-footer]].each do |bar|
      box = page.evaluate_script("document.querySelector(#{bar.to_json}).getBoundingClientRect().toJSON()")
      assert_in_delta 0, box["left"], 1, bar
      assert_in_delta width, box["right"], 1, bar
    end
    assert_selector "#page-header a", text: "New Customer"
    table = page.evaluate_script("document.querySelector('.data-table').getBoundingClientRect().right")
    assert_in_delta width, table, 20

    find("[data-aat-sidebar-toggle]").click
    page.current_window.resize_to(700, 800)
    assert_operator page.evaluate_script("(w => w.scrollWidth - w.clientWidth)(document.querySelector('.index-as-table'))"), :>, 0
  end

  def test_a_bar_with_a_side_margin_does_not_widen_an_index_that_fits
    page.current_window.resize_to(1440, 900)
    visit "/admin/quiet_orders"
    page.execute_script("document.querySelector('[data-aat-footer]').style.marginInline = '2rem'")
    width = page.evaluate_script("document.documentElement.clientWidth")
    assert_equal width, page.evaluate_script("document.documentElement.scrollWidth")
    assert_in_delta width - 32, page.evaluate_script("document.querySelector('[data-aat-footer]').getBoundingClientRect().right"), 1
  end

  def test_wide_table_outside_an_index_keeps_its_own_scroll
    page.current_window.resize_to(1100, 800)
    visit "/admin/components"
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 1100
  end

  def test_action_item_dropdown_items_take_clicks_over_the_index_toolbar_and_flashes
    page.current_window.resize_to(1280, 800)
    ["/admin/menu_orders", "/admin/menu_orders?flash=1"].each do |path|
      visit path
      find("button", text: "New export").click
      hits = page.evaluate_script(<<~JS)
        [...document.querySelectorAll("#new-export a, [data-test-action-items] a[href*='to=']")].filter((a) => a.offsetParent).map((a) => {
          const box = a.getBoundingClientRect()
          const hit = document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
          return a.contains(hit) ? a.textContent.trim() : hit.className
        })
      JS
      assert_equal %w[CSV XML JSON PDF], hits, path
    end
    assert_selector ".aat-flash", count: 2
    find("a[href$='to=xml']").click
    assert_text "xml"
  end

  def test_a_confirm_dialog_from_an_index_title_bar_takes_clicks
    page.current_window.resize_to(1280, 800)
    visit "/admin/menu_orders"
    position = "getComputedStyle(document.getElementById('page-header')).position"
    # The closed dialog is rendered by the server, without the .hidden class.
    assert_equal "sticky", page.evaluate_script(position)
    find("button", text: "Purge exports").click
    assert_selector "#purge-exports", visible: :visible
    assert_equal "relative", page.evaluate_script(position)
    hits = page.evaluate_script(<<~JS)
      [...document.querySelectorAll("#purge-exports button")].filter((b) => b.offsetParent).map((b) => {
        const box = b.getBoundingClientRect()
        const hit = document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
        return b.contains(hit) ? b.textContent.trim() : String(hit.className)
      })
    JS
    assert_equal %w[Confirm Cancel], hits
    within("#purge-exports") { click_button "Cancel" }
    assert_no_selector "#purge-exports", visible: :visible
    assert_equal "sticky", page.evaluate_script(position)
  end

  def test_the_menus_ask_each_item_once_per_request
    calls = Hash.new(0)
    # Loading ActiveAdmin resets its menus; load it before adding to one.
    ActiveAdmin.application.load! unless ActiveAdmin.application.loaded?
    menu = ActiveAdmin.application.namespace(:admin).fetch_menu(:default)
    shown = true
    menu.add(id: "counted", label: "Counted", priority: 99) do |top|
      top.add(id: "counted_group", label: "Group") do |group|
        %w[a b c].each do |name|
          group.add(id: "counted_#{name}", label: -> { calls["label #{name}"] += 1; "Counted #{name}" },
                    url: -> { calls["url #{name}"] += 1; "/admin/customers?#{name}" }, if: -> { calls["if #{name}"] += 1; shown })
        end
      end
    end
    partials = Hash.new(0)
    count = ->(event) { partials[File.basename(event.payload[:identifier])] += 1 }
    visit "/admin/customers"
    calls.clear
    ActiveSupport::Notifications.subscribed(count, "render_partial.action_view") { visit "/admin/customers" }
    assert_selector "[data-item-id='counted_a']", count: 2, visible: :all
    assert_equal [1], calls.values.uniq
    assert_equal 9, calls.size
    assert_equal 1, partials["_menu_drawer.html.erb"]
    assert_equal all("[data-aat-top-item]", visible: :all).size, partials["_menu_flyout.html.erb"]
    # The answers last for one request.
    shown = false
    visit "/admin/customers"
    assert_no_selector "[data-item-id='counted']", visible: :all
  ensure
    menu&.children&.delete("counted")
  end

  def test_only_a_page_with_an_index_table_pins_the_bars
    page.current_window.resize_to(1280, 800)
    positions = "['#page-header', '[data-aat-footer]'].map((bar) => getComputedStyle(document.querySelector(bar)).position)"
    {"/admin/customers" => "sticky", "/admin/customers/1" => "static"}.each do |path, position|
      visit path
      assert_equal [position] * 2, page.evaluate_script(positions), path
    end
  end

  # Chrome merges the subjects of all rules with :has(), so one wide subject
  # makes every added element restyle the page: 25ms per searchable select.
  def test_no_rule_with_has_ends_in_a_wide_subject
    visit "/admin/customers"
    selectors = page.evaluate_script(<<~JS)
      (() => {
        const found = []
        const walk = (rules) => [...rules].forEach((rule) => {
          if (rule.selectorText?.includes(":has(")) found.push(rule.selectorText)
          if (rule.cssRules) walk(rule.cssRules)
        })
        ;[...document.styleSheets].forEach((sheet) => walk(sheet.cssRules))
        return found
      })()
    JS
    refute_empty selectors
    group = /(?<group>\((?:[^()]|\g<group>)*\))/
    wide = selectors.select do |selector|
      after = selector.gsub(/:has#{group}/, "HAS").gsub(/:not#{group}/, "")
      after.match?(/HAS.*[\s>+~](?:\*|:(?!where|is)[\w-]+|\[class[*^$|~]?=[^\]]*\])?\z/m) || after.match?(/HAS.*\[class\*=/m) ||
        after.match?(/attributes-table.*HAS.*(?:tr|th|td)\b/m) || after.match?(/HAS[\s\S]*> a\z/)
    end
    assert_empty wide
  end

  def test_column_chooser_hides_columns_and_remembers_them
    visit "/admin/menu_orders"
    page.execute_script("localStorage.clear()")
    visit "/admin/menu_orders"
    click_button "Columns"
    assert_equal %w[Reference Status Lines], all(".aat-column-chooser-menu label").map { |label| label.text.strip }
    status = "Array.from(document.querySelector('.index-as-table > .data-table').rows).map((row) => row.cells[3].hidden)"
    assert_equal [false], page.evaluate_script(status).uniq
    within(".aat-column-chooser-menu") { uncheck "Status" }
    assert_equal [true], page.evaluate_script(status).uniq
    visit "/admin/menu_orders"
    assert_equal [true], page.evaluate_script(status).uniq
    click_button "Columns"
    within(".aat-column-chooser-menu") { check "Status" }
    assert_equal [false], page.evaluate_script(status).uniq
    find("[data-test-page-header] h2").click
    assert_no_selector ".aat-column-chooser-menu", visible: :visible
  end

  def test_column_chooser_is_off_by_default_and_an_index_can_override_it
    visit "/admin/customers"
    assert_selector "[data-aat-page]"
    assert_no_selector ".aat-column-chooser"
    ActiveAdminTheme.column_chooser = true
    visit "/admin/customers"
    assert_selector ".aat-column-chooser button[title='Columns'][aria-label='Columns'] svg"
    visit "/admin/quiet_orders"
    assert_selector "[data-aat-page]"
    assert_no_selector ".aat-column-chooser"
  ensure
    ActiveAdminTheme.column_chooser = nil
  end

  def test_column_chooser_keeps_an_unsortable_id_and_tells_same_titles_apart
    visit "/admin/chooser_orders"
    page.execute_script("localStorage.clear()")
    visit "/admin/chooser_orders"
    assert_selector ".aat-columns .aat-column", count: 2
    click_button "Columns"
    assert_equal %w[Status Status Reference], all(".aat-column-chooser-menu label").map { |label| label.text.strip }
    hidden = "Array.from(document.querySelector('.index-as-table > .data-table').rows[0].cells).map((cell) => cell.hidden)"
    all(".aat-column-chooser-menu input")[1].uncheck
    assert_equal [false, false, true, false], page.evaluate_script(hidden)
    visit "/admin/chooser_orders"
    assert_equal [false, false, true, false], page.evaluate_script(hidden)
    click_button "Columns"
    all(".aat-column-chooser-menu input")[0].uncheck
    all(".aat-column-chooser-menu input")[1].check
    visit "/admin/chooser_orders"
    assert_equal [false, true, false, false], page.evaluate_script(hidden)
  end

  def test_column_chooser_items_take_clicks_on_a_scrolled_index
    page.current_window.resize_to(1000, 700)
    visit "/admin/menu_orders?flash=1"
    page.execute_script("window.scrollTo({left: 100, top: 100, behavior: 'instant'})")
    click_button "Columns"
    hits = page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".aat-column-chooser-menu label")].map((label) => {
        const box = label.getBoundingClientRect()
        const hit = document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2)
        return label.contains(hit) ? label.textContent.trim() : String(hit.className)
      })
    JS
    assert_equal %w[Reference Status Lines], hits
  end

  def test_index_table_header_sticks_under_the_top_bar
    page.current_window.resize_to(1280, 500)
    visit "/admin/customers"
    assert_selector "[data-aat-sticky-thead]"
    th = "document.querySelector('.data-table thead th').getBoundingClientRect().top"
    page.execute_script("window.scrollTo(0, 600)")
    assert_in_delta 40, page.evaluate_script(th), 1

    # A panel scrolls on its own, so with-sticky-headers in it does nothing.
    visit "/admin/wide_table"
    page.execute_script("const t = document.getElementById('sticky-table-for'); window.scrollTo({top: t.getBoundingClientRect().top + window.scrollY + 200, behavior: 'instant'})")
    assert_equal "static", page.evaluate_script("getComputedStyle(document.querySelector('#sticky-table-for thead th')).position")
    assert_equal "auto", page.evaluate_script("getComputedStyle(document.getElementById('sticky-table-for').parentElement).overflowX")
    assert_equal "static", page.evaluate_script("getComputedStyle(document.querySelector('table.wide-demo thead th')).position")

    visit "/admin/menu_orders"
    assert_equal "sticky", page.evaluate_script("getComputedStyle(document.querySelector('.index-as-table > .data-table > thead th')).position")
    assert_equal "static", page.evaluate_script("getComputedStyle(document.querySelector('table.nested-lines thead th')).position")

    page.current_window.resize_to(700, 500)
    visit "/admin/customers"
    assert_equal "static", page.evaluate_script("getComputedStyle(document.querySelector('.data-table thead th')).position")
  end

  def test_index_table_header_can_be_turned_off
    ActiveAdminTheme.sticky_table_header = false
    visit "/admin/customers"
    assert_selector "[data-aat-page]"
    assert_no_selector "[data-aat-sticky-thead]"
    assert_equal "static", page.evaluate_script("getComputedStyle(document.querySelector('.data-table thead th')).position")
  ensure
    ActiveAdminTheme.sticky_table_header = nil
  end

  def test_wide_index_tables_scroll_inside_their_wrapper_not_the_page
    page.current_window.resize_to(390, 800)
    visit "/admin/customers"
    scroll = page.evaluate_script("document.documentElement.scrollWidth")
    assert_operator scroll, :<=, 390
    assert page.evaluate_script("(() => { const w = document.querySelector('.index-as-table'); return w.scrollWidth > w.clientWidth })()")
  end

  def test_index_cells_stay_on_one_line_and_other_tables_wrap
    visit "/admin/customers"
    assert_equal "nowrap", page.evaluate_script("getComputedStyle(document.querySelector('table.data-table tbody td')).whiteSpace")
    visit "/admin/components"
    assert_equal "normal", page.evaluate_script("getComputedStyle(document.querySelector('#table-for td')).whiteSpace")
  end

  def test_server_clock_renders_and_ticks
    visit "/admin/customers"
    assert_selector "[data-server-clock] .clock-time", text: /\A\d{2}:\d{2}:\d{2}\s+\S+\z/
    first = find("[data-server-clock] .clock-time").text
    assert_no_selector "[data-server-clock] .clock-time", text: first, wait: 3
    data = find("[data-server-clock] [data-servertime-epoch]", visible: :all)
    assert_equal Time.zone.tzinfo.identifier, data["data-servertime-zone"]
  end

  def test_server_clock_without_a_zone_keeps_the_server_text
    visit "/admin/customers"
    assert_selector "[data-server-clock] .clock-time", text: /\d{2}:\d{2}:\d{2}/
    execute_script(<<~JS)
      document.querySelector("[data-servertime]").removeAttribute("data-servertime-zone")
      document.querySelector("[data-server-clock] .clock-time").textContent = "12:00:00 SRV"
      document.dispatchEvent(new Event("turbo:load"))
    JS
    sleep 1.5
    assert_equal "12:00:00 SRV", find("[data-server-clock] .clock-time").text
  end

  def test_header_has_user_and_logout
    visit "/admin/customers"
    assert_selector "[data-test-current-user]", text: "Demo Admin"
    assert_selector "#site-header a.aat-logout"
  end

  def test_footer_shows_the_product_version_and_extra
    visit "/admin/customers"
    assert_selector "[data-aat-footer] [data-aat-footer-product]", text: "Theme Demo 1.2.3"
    assert_selector "[data-aat-footer] a[href='/admin']", text: "Changelog"
  end

  def test_site_title_links_to_the_admin_root
    visit "/admin/customers"
    assert_selector "h1[data-test-site-title] a[href='/admin']", text: "ActiveAdmin Theme Demo"
  end

  def test_action_items_are_buttons
    visit "/admin/customers"
    background = page.evaluate_script("getComputedStyle(document.querySelector('[data-test-action-items] a')).backgroundColor")
    refute_equal "rgba(0, 0, 0, 0)", background
  end

  def test_crisscross_marks_row_and_column_and_the_row_click_ticks_its_checkbox
    visit "/admin/customers"
    cells = all("table.data-table tbody tr:nth-child(2) td")
    cells[3].click
    assert_selector "table.data-table td[data-selected-cell]", count: 1
    assert_selector "table.data-table tbody td[data-selected]", minimum: 30
    assert find("table.data-table tbody tr:nth-child(2) input[type=checkbox]").checked?
    cells[3].click
    refute find("table.data-table tbody tr:nth-child(2) input[type=checkbox]").checked?
  end

  def test_a_row_unchecked_after_select_all_loses_the_selected_class
    visit "/admin/customers"
    find(".batch-actions-toggle-all").click
    assert_selector "table.data-table tbody tr.selected", count: 30
    all("table.data-table tbody tr:nth-child(2) td")[3].click
    refute find("table.data-table tbody tr:nth-child(2) input[type=checkbox]").checked?
    assert_selector "table.data-table tbody tr.selected", count: 29
    assert_no_selector "table.data-table tbody tr:nth-child(2).selected"
  end

  def test_a_checked_row_is_highlighted
    visit "/admin/customers"
    checkbox = find("table.data-table tbody tr:nth-child(2) input[type=checkbox]")
    refute_equal selected_row_color, row_color(3)
    checkbox.click
    find("[data-test-page-header] h2").hover # a hovered row shows the hover color
    assert_equal selected_row_color, row_color(3)
    checkbox.click
    find("[data-test-page-header] h2").hover
    refute_equal selected_row_color, row_color(3)
  end

  def selected_row_color
    page.evaluate_script("(() => { const d = document.createElement('div'); d.style.color = 'var(--aat-selected-row)'; document.body.append(d); const c = getComputedStyle(d).color; d.remove(); return c })()")
  end

  # The background of row 2's cell +index+.
  def row_color(index)
    page.evaluate_script("getComputedStyle(document.querySelectorAll('table.data-table tbody tr:nth-child(2) td')[#{index}]).backgroundColor")
  end

  def test_row_click_selects_can_be_turned_off
    ActiveAdminTheme.row_click_selects = false
    visit "/admin/customers"
    assert_selector "[data-aat-page]"
    all("table.data-table tbody tr:nth-child(2) td")[3].click
    assert_selector "table.data-table td[data-selected-cell]", count: 1
    refute find("table.data-table tbody tr:nth-child(2) input[type=checkbox]").checked?
  ensure
    ActiveAdminTheme.row_click_selects = nil
  end

  def test_tabs_switch_panels
    visit "/admin/customers/1"
    assert_selector "[role=tab]", count: 2
    assert_selector "#notes", visible: :visible
    assert_no_selector "#raw", visible: :visible
    find("[role=tab]", text: "Raw").click
    assert_selector "#raw", visible: :visible
    assert_no_selector "#notes", visible: :visible
  end

  def test_tabs_ids_are_unique_and_start_with_a_letter
    visit "/admin/tabs"
    ids = all("[id]", visible: :all).map { |element| element[:id] }
    assert_equal ids.uniq, ids
    assert_equal %w[summary tab-2024 explicit-1 summary-2 tab-2024-2 explicit-2 flow-links], all(".aat-tab-panel", visible: :all).map { |panel| panel[:id] }
    assert_selector "#flow-links-tab", text: "Flow Links"
    assert_empty all("[role=tab]", visible: :all).map { |tab| tab["data-tabs-target"] }.reject { |target| target.match?(/\A#[a-z]/) }
    second = all(".aat-tabs")[1]
    second.find("[role=tab]", text: "2024").click
    assert_selector "#tab-2024-2", text: "Year 2", visible: :visible
    assert_selector "#summary", text: "Summary 1", visible: :visible
    assert_no_selector "#summary-2", visible: :visible
  end

  def test_columns_split_by_ratio_and_stack_on_mobile
    visit "/admin/columns"
    widths = page.evaluate_script("[...document.querySelectorAll('.aat-columns')[0].children].map(c => c.getBoundingClientRect().width)")
    assert_in_delta 3.0, widths[1] / widths[0], 0.4
    page.current_window.resize_to(390, 800)
    visit "/admin/columns"
    tops = page.evaluate_script("[...document.querySelectorAll('.aat-columns')[0].children].map(c => c.getBoundingClientRect().top)")
    assert_operator tops[1], :>, tops[0]
    side = page.evaluate_script("[...document.querySelectorAll('.aat-columns')[1].children].map(c => c.getBoundingClientRect().top)")
    assert_equal side[0], side[1]
  end

  def test_columns_wrap_instead_of_clipping
    visit "/admin/columns"
    lines = page.evaluate_script("new Set([...document.querySelectorAll('.aat-columns')[4].children].map(c => Math.round(c.getBoundingClientRect().top))).size")
    assert_operator lines, :>, 1
  end

  def test_action_items_sit_below_the_title_on_a_phone_and_beside_it_on_a_desktop
    rect = ->(selector) { page.evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().toJSON()") }
    page.current_window.resize_to(390, 800)
    visit "/admin/confirm_dialog"
    assert_selector "#action-items > *", count: 4
    title = rect.call("#page-header h2")
    items = rect.call("#action-items")
    assert_operator items["top"], :>=, title["bottom"]
    assert_operator rect.call("#page-header > div")["width"], :>, 350
    assert page.evaluate_script("(() => { const e = document.querySelector('#page-header h2'); return e.scrollWidth <= e.clientWidth })()")
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 390

    page.current_window.resize_to(1280, 900)
    visit "/admin/confirm_dialog"
    title = rect.call("#page-header h2")
    items = rect.call("#action-items")
    assert_operator items["left"], :>, title["right"]
    assert_operator items["top"], :<, title["bottom"]
    assert_in_delta 1280 - 16, items["right"], 20
  end

  def test_sidebar_title_keeps_a_string_name_and_titlecases_a_symbol
    I18n.backend.store_translations(:en, active_admin: {sidebars: {translated_one: "From I18n"}})
    visit "/admin/shipments/1"
    assert_equal ["Estimated spend", "Quick Notes", "From I18n"], all("[data-aat-sidebar] .panel .panel-title").map(&:text)
    visit "/admin/shipments"
    assert_selector "[data-aat-sidebar] .panel .panel-title", exact_text: "Filters"
  ensure
    I18n.backend.reload!
  end

  def test_show_page_and_sidebar_are_panels
    visit "/admin/customers/1"
    assert_selector ".panel .panel-title", text: "Customer Details"
    assert_selector "[data-aat-sidebar] .panel .panel-title", text: "Help"
  end
end
