# The README screenshots under img/: the main pages and components of the
# dummy app, in light and dark mode.
#   bundle exec rake screenshots
require_relative "capybara_boot"
require "fileutils"

# A Session, not Capybara::DSL: top-level DSL methods land on Object, and
# `page` then collides with Kaminari's scope.
browser = Capybara::Session.new(:cuprite, Dummy::Application)
out = File.expand_path("../img", __dir__)
FileUtils.mkdir_p(out)

shot = lambda do |name, path, mode: "light", width: 1280, height: 800, full: false, &before|
  browser.current_window.resize_to(width, height)
  browser.visit path
  browser.execute_script("localStorage.setItem('theme', '#{mode}')")
  browser.visit path
  before&.call(browser)
  file = File.join(out, "#{name}.png")
  browser.driver.save_screenshot(file, full: full)
  puts file
end

shot.("index", "/admin/customers")
shot.("index-dark", "/admin/customers", mode: "dark")
shot.("show", "/admin/customers/1")
shot.("show-dark", "/admin/customers/1", mode: "dark")
shot.("form", "/admin/shipments/new") do |b|
  b.find("#shipment_product_input .ts-control").click
  b.find("#shipment_product_input .dropdown-input").send_keys("Product 01")
  b.find("#shipment_product_input .ts-dropdown .option", match: :first)
end
shot.("components", "/admin/components", height: 1000)
shot.("confirm-dialog", "/admin/confirm_dialog") do |b|
  b.find("[data-modal-target='action-confirm']").click
  b.find("#action-confirm", visible: true)
end
shot.("mobile", "/admin/customers", width: 390, height: 844)
browser.execute_script("localStorage.removeItem('theme')")
browser.quit
