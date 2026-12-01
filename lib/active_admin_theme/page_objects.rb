# Page objects for the theme, built on the active_admin_page_objects gem.
# Test code only: load it from a spec helper with
#   require "active_admin_theme/page_objects"
# The theme itself never requires this file, and the gemspec does not depend
# on active_admin_page_objects.
require "active_admin_page_objects"

ActiveAdminPageObjects.check_version!(">= 2.0.0.a", "< 3.0.0.a", plugin: "active_admin_theme")
# Gem commits before 8ec1677d also say 2.0.0.alpha but lack StatusTag, which
# the theme's page objects extend.
unless defined?(ActiveAdminPageObjects::StatusTag)
  raise ActiveAdminPageObjects::IncompatibleVersion,
        "active_admin_theme page objects need active_admin_page_objects 8ec1677d or later, which defines StatusTag"
end

module ActiveAdminTheme
  module PageObjects
    class << self
      # The `exact:` default of SearchableSelectField#fill and #choose and
      # SearchableSelectFilter#select_option. false picks the only option whose
      # label contains the text. An `exact:` argument wins.
      attr_writer :searchable_select_exact

      def searchable_select_exact
        @searchable_select_exact.nil? || @searchable_select_exact
      end
    end
  end
end

require "active_admin_theme/page_objects/selectors"
require "active_admin_theme/page_objects/component"
require "active_admin_theme/page_objects/main_menu"
require "active_admin_theme/page_objects/tabs"
require "active_admin_theme/page_objects/sidebar"
require "active_admin_theme/page_objects/searchable_select"
require "active_admin_theme/page_objects/confirm_dialog"
require "active_admin_theme/page_objects/dropdown_menu"
require "active_admin_theme/page_objects/secret_reveal"
require "active_admin_theme/page_objects/lazy_load"
require "active_admin_theme/page_objects/panel"
require "active_admin_theme/page_objects/notice"
require "active_admin_theme/page_objects/link_list"
require "active_admin_theme/page_objects/status_tag"
require "active_admin_theme/page_objects/truncate_text"
require "active_admin_theme/page_objects/tooltip"
require "active_admin_theme/page_objects/pre_wrap"
require "active_admin_theme/page_objects/columns"
require "active_admin_theme/page_objects/flashes"
require "active_admin_theme/page_objects/layout"
