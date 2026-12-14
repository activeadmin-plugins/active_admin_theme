# ActiveAdmin first: Rails prepends each engine's view path in the order the
# engine classes are defined, so the theme's partials win over ActiveAdmin's
# only when ActiveAdmin::Engine is defined before ActiveAdminTheme::Engine.
require "active_admin"
require "active_admin_theme/version"

module ActiveAdminTheme
  # True when ActiveAdmin has the layout partials the theme overrides
  # (activeadmin/activeadmin#9149 and #9150).
  def self.layout_hooks?
    ActiveAdmin::Engine.root.join("app/views/active_admin/_page_heading.html.erb").exist?
  end
end

require "active_admin_theme/engine"

module ActiveAdminTheme
  # ES modules the layout imports after ActiveAdmin's own entry point. Edit the
  # list in an initializer to load fewer scripts or to add the opt-in ones:
  #   ActiveAdminTheme.javascripts -= %w[active_admin_theme/table_crisscross]
  #   ActiveAdminTheme.javascripts += %w[active_admin_theme/secret_reveal]
  DEFAULT_JAVASCRIPTS = %w[
    active_admin_theme/layout
    active_admin_theme/server_clock
    active_admin_theme/tabs
    active_admin_theme/dropdown_menu
    active_admin_theme/table_crisscross
    active_admin_theme/column_chooser
    active_admin_theme/index_state
    active_admin_theme/searchable_select
    active_admin_theme/confirm_dialog
    active_admin_theme/styled_confirm
    active_admin_theme/panel_toggle
    active_admin_theme/theme_toggle
    active_admin_theme/date_input
  ].freeze

  class << self
    # Page size of a searchable_select_options endpoint that declares no per_page:. Nil means 50.
    attr_accessor :searchable_select_per_page

    # A select with fewer options than this shows no search box. Nil, the
    # default, always shows it. Selects that load their options ignore it.
    attr_accessor :searchable_select_search_min_options

    # False lets the searchable_select_options endpoints write the session, so a
    # search extends a session timeout. A reply that comes after a form submit
    # can then put the old session cookie back and lose the flash.
    attr_writer :searchable_select_skip_session

    def searchable_select_skip_session
      @searchable_select_skip_session.nil? ? true : @searchable_select_skip_session
    end

    attr_writer :javascripts, :searchable_select_all, :searchable_select_min_chars, :sticky_table_header,
      :row_click_selects, :column_chooser, :remember_index_state, :styled_confirm
    # nil keeps ActiveAdmin's "Powered by" footer; any of the three replaces it.
    # footer_extra, site_title_link and site_title_image are a String, or a Proc run in the view.
    # site_title_link false or nil leaves the title as plain text. site_title_image,
    # a path or URL, shows a logo instead of the title text, which becomes its alt text.
    attr_accessor :footer_product_name, :footer_version, :footer_extra, :site_title_link, :site_title_image

    def javascripts
      @javascripts ||= DEFAULT_JAVASCRIPTS.dup
    end

    # True when active_admin_theme/searchable_select upgrades every filter and
    # form select. False leaves it to `as: :searchable_select` and `tom_select:`.
    def searchable_select_all
      @searchable_select_all.nil? ? true : @searchable_select_all
    end

    # True when the header row of an index table stays under the top bar while
    # the page scrolls, from 768px up. False turns it off.
    def sticky_table_header
      @sticky_table_header.nil? ? true : @sticky_table_header
    end

    # True when a click on an index row ticks its batch checkbox, as in
    # ActiveAdmin 4. False keeps the v3 behavior: the click only highlights.
    def row_click_selects
      @row_click_selects.nil? ? true : @row_click_selects
    end

    # True when a `data-confirm` asks in a dialog with the confirm_dialog look.
    # False keeps the browser's own.
    def styled_confirm
      @styled_confirm.nil? ? true : @styled_confirm
    end

    # True when every index table gets a "Columns" menu that hides columns.
    # `index column_chooser:` overrides it for one index.
    def column_chooser
      @column_chooser.nil? ? false : @column_chooser
    end

    # True when an index remembers its filters, sort, scope and page size, and
    # restores them on a visit to its bare path. `index remember_state:`
    # overrides it for one index.
    def remember_index_state
      @remember_index_state.nil? ? false : @remember_index_state
    end

    # Characters to type before a searchable select asks its endpoint.
    def searchable_select_min_chars
      @searchable_select_min_chars || 3
    end

    # Globs of the theme's files that hold Tailwind class names.
    def tailwind_content
      root = Engine.root
      [root.join("app/**/*.{arb,erb,html,rb,js}").to_s, root.join("lib/**/*.rb").to_s]
    end

    # `@source` lines for a host's Tailwind CSS. With relative_to (a directory),
    # paths are relative to it, so the lines hold no machine-specific path.
    def tailwind_sources(relative_to: nil)
      tailwind_content.map do |glob|
        glob = Pathname.new(glob).relative_path_from(Pathname.new(relative_to).expand_path).to_s if relative_to
        %(@source "#{glob}";)
      end
    end
  end
end
