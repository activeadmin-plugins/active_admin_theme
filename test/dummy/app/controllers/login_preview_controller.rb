# The dummy has no Devise. This page renders the theme's logged-out layout
# with ActiveAdmin's stock login card, after an empty wrapper of the host.
class LoginPreviewController < ApplicationController
  layout "active_admin_logged_out"
  helper ActiveAdmin::LayoutHelper

  def show
    @page_title = "Login"
    render layout: true, html: <<~HTML.html_safe
      <div id="host-empty-wrapper">
      </div>
      <div id="login-card" class="p-6 sm:p-8 space-y-4 md:space-y-6 w-full sm:max-w-md bg-white sm:rounded-md shadow dark:border dark:bg-gray-800/50 dark:border-gray-800">
        <h2 class="text-xl font-bold text-gray-900 md:text-2xl dark:text-white">Admin Login</h2>
        <p>The form goes here.</p>
        <div class="mt-6 text-sm"><a href="#">Forgot your password?</a></div>
      </div>
    HTML
  end
end
