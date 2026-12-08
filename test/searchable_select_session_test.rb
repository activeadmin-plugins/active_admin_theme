# The options endpoint leaves the session cookie alone: a reply that comes
# after a form submit would put the old cookie back and lose the flash. No browser.
ENV["RAILS_ENV"] ||= "test"
require_relative "dummy/config/environment"
require "minitest/autorun"

class SearchableSelectSessionTest < Minitest::Test
  OPTIONS = "/admin/customers/all_options".freeze
  KEY = "_dummy_session".freeze

  # Login and access failures that a test switches on.
  module DenyRead
    def authorized?(action, subject = nil) = (subject == Customer && action == :read) ? false : super
  end

  ApplicationController.class_eval do
    private

    def refuse_login
      redirect_to "/login", alert: "Sign in first" if request.path == OPTIONS
    end

    def renew_login
      request.session_options[:renew] = true
    end
  end

  def teardown
    ActiveAdminTheme.searchable_select_skip_session = nil
    ActiveAdmin.application.namespace(:admin).authentication_method = false
  end

  def client(cookie = nil)
    ActionDispatch::Integration::Session.new(Rails.application).tap { |session| session.cookies[KEY] = cookie if cookie }
  end

  def session_cookie(response)
    Array(response.headers["set-cookie"]).join("\n")[/#{KEY}=([^;]+)/, 1]
  end

  # Searches with the cookie from before the submit, and gives the browser the
  # reply's cookie after it. Returns the page the submit redirects to.
  def page_after_a_late_reply
    browser = client
    browser.get "/admin/orders/new"
    old = browser.cookies[KEY]
    token = browser.response.body[/name="authenticity_token" value="([^"]+)"/, 1]
    browser.post "/admin/orders", params: {authenticity_token: token, order: {reference: "LATE"}}
    assert_equal 303, browser.response.status
    late = client(old)
    late.get OPTIONS
    assert_equal 200, late.response.status
    written = session_cookie(late.response)
    browser.cookies[KEY] = CGI.unescape(written) if written
    browser.follow_redirect!
    browser.response.body
  ensure
    Order.where(reference: "LATE").delete_all
  end

  def test_the_flash_survives_a_late_options_reply
    assert_includes page_after_a_late_reply, "Order was successfully created"
  end

  def test_the_setting_writes_the_session_again
    ActiveAdminTheme.searchable_select_skip_session = false
    refute_includes page_after_a_late_reply, "Order was successfully created"
  end

  def failure(headers)
    session = client
    session.get OPTIONS, headers: headers
    cookie = session_cookie(session.response)
    flash = session.request.flash.to_h
    [session.response.status, session.response.headers["location"], cookie.nil?, flash]
  end

  def both_settings(headers = {})
    [true, false].map do |skip|
      ActiveAdminTheme.searchable_select_skip_session = skip
      failure(headers)
    end
  end

  def test_a_login_failure_keeps_its_redirect_and_flash
    ActiveAdmin.application.namespace(:admin).authentication_method = :refuse_login
    skipped, written = both_settings
    assert_equal [302, "http://www.example.com/login", false, {"alert" => "Sign in first"}], skipped
    assert_equal written, skipped
  end

  def test_an_authorization_failure_keeps_its_redirect_and_flash
    adapter = ActiveAdmin.application.namespace(:admin).authorization_adapter
    denied = Class.new(ActiveAdmin::AuthorizationAdapter) { include DenyRead }
    ActiveAdmin.application.namespace(:admin).authorization_adapter = denied
    skipped, written = both_settings("Accept" => "text/html")
    assert_equal 302, skipped[0]
    refute skipped[2]
    refute_empty skipped[3]
    assert_equal written, skipped
    json = both_settings("Accept" => "application/json")
    assert_operator json[0][0], :>=, 400
    assert_equal json[1], json[0]
  ensure
    ActiveAdmin.application.namespace(:admin).authorization_adapter = adapter
  end

  # Signing in from a remember-me cookie renews the session id, which must reach the browser.
  def test_a_renewed_session_is_written
    ActiveAdmin.application.namespace(:admin).authentication_method = :renew_login
    session = client
    session.get OPTIONS
    assert_equal 200, session.response.status
    assert session_cookie(session.response)
  end
end
