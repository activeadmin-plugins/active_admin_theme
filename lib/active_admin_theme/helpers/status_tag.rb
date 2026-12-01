require_relative "../views/status_tag"

module ActiveAdminTheme
  module Helpers
    module StatusTag
      # The status_tag component as an html_safe String, built with Rails tag
      # helpers: status_tag("Late", color: "#b91c1c"). Inside Arbre the
      # component's builder method wins over this helper.
      def status_tag(status, options = {}, **keywords)
        ActiveAdmin::Views::StatusTag.html(status, **options, **keywords)
      end
    end
  end
end

ActiveSupport.on_load(:action_view) { include ActiveAdminTheme::Helpers::StatusTag }
