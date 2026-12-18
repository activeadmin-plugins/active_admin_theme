class ApplicationController < ActionController::Base
  DemoUser = Struct.new(:name)

  private

  # Stands in for Devise's current user so the header's user area renders.
  def current_admin_user
    return Customer.first if controller_name == "comments" # a comment's author is a record

    session[:admin_user_id] # a login reads the session on every request
    DemoUser.new("Demo Admin")
  end
end
