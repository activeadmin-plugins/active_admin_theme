module ActiveAdminTheme
  module Helpers
    module Config
      SEARCHABLE_SELECT_TEXTS = {
        any: "Any",
        form_placeholder: "",
        no_results: "No results matched",
        type_to_search: "Type %{count} chars to search...",
        loading: "Loading...",
        loading_more: "Loading more...",
        no_more_results: "No more results",
        select_parent_first: "Select the parent first",
        add: "Add"
      }.freeze

      # The settings the theme's scripts read, as a JSON element. Texts come
      # from `active_admin_theme.searchable_select.*` and
      # `active_admin_theme.confirm_dialog.*` with English defaults.
      def active_admin_theme_config_tag
        texts = SEARCHABLE_SELECT_TEXTS.to_h do |key, default|
          [key.to_s.camelize(:lower), I18n.t("active_admin_theme.searchable_select.#{key}", default: default)]
        end
        dialog_texts = {confirm: "Confirm", cancel: "Cancel"}.to_h { |key, default| [key, I18n.t("active_admin_theme.confirm_dialog.#{key}", default: default)] }
        config = {searchableSelect: {all: ActiveAdminTheme.searchable_select_all, minChars: ActiveAdminTheme.searchable_select_min_chars,
                                    searchMinOptions: ActiveAdminTheme.searchable_select_search_min_options, texts: texts},
                  confirmDialog: {styled: ActiveAdminTheme.styled_confirm, texts: dialog_texts}}
        content_tag(:script, json_escape(config.to_json).html_safe, type: "application/json", id: "active-admin-theme-config")
      end

      # The "Columns" menu label for an index page with the chooser on, or nil.
      # `index column_chooser:` wins over ActiveAdminTheme.column_chooser.
      def active_admin_theme_column_chooser_label
        return unless active_admin_theme_index_option(:column_chooser, ActiveAdminTheme.column_chooser)

        I18n.t("active_admin_theme.column_chooser.label", default: "Columns")
      end

      # True on an index page that remembers its state.
      # `index remember_state:` wins over ActiveAdminTheme.remember_index_state.
      def active_admin_theme_remember_index_state?
        active_admin_theme_index_option(:remember_state, ActiveAdminTheme.remember_index_state)
      end

      # The top level of the current menu, with each item's answers kept for this view.
      def active_admin_theme_menu_items
        MenuCache.start(self)
        current_menu.items(self)
      end

      # True when the page content, rendered before the layout, has an index table.
      def active_admin_theme_index_table?
        content_for(:layout).to_s.include?("index-as-table")
      end

      # True on a resource's new and edit pages, also when a failed save renders them again.
      def active_admin_theme_form_page?
        %w[new create edit update].include?(controller.action_name) && active_admin_config.is_a?(ActiveAdmin::Resource)
      end

      # An `index` option of the current index page, else +default+; false off an index page.
      def active_admin_theme_index_option(name, default)
        return false unless controller.action_name == "index" && active_admin_config.is_a?(ActiveAdmin::Resource)

        option = active_admin_config.get_page_presenter(:index, params[:as])&.options&.[](name)
        option.nil? ? default : option
      end

      # ActiveAdminTheme.footer_extra: a String, or a Proc run in the view.
      def active_admin_theme_footer_extra
        active_admin_theme_resolve(ActiveAdminTheme.footer_extra)
      end

      # ActiveAdminTheme.site_title_image as a path or URL, or nil for the text title.
      def active_admin_theme_site_title_image
        active_admin_theme_resolve(ActiveAdminTheme.site_title_image).presence
      end

      # ActiveAdminTheme.site_title_link as a path, or nil when the title is not a link.
      def active_admin_theme_site_title_link
        active_admin_theme_resolve(ActiveAdminTheme.site_title_link).presence
      end

      private

      def active_admin_theme_resolve(value)
        value.respond_to?(:call) ? instance_exec(&value) : value
      end
    end
  end
end

ActiveSupport.on_load(:action_view) { include ActiveAdminTheme::Helpers::Config }
