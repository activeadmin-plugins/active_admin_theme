module ActiveAdminTheme
  # ActiveAdmin 4 dropped submenus deeper than one level (its UPGRADING.md), and
  # Menu#add raises TypeError for `parent: ["Customer", "Settings"]`. This puts
  # back ActiveAdmin 3's parent chain; the theme's menus render any depth.
  module NestedMenu
    def add(options, &block)
      chain = options[:parent]
      return super unless chain.is_a?(Array)

      first, *rest = chain
      return super(options.except(:parent), &block) unless first

      node = self[first] || add(label: first)
      node.add(rest.empty? ? options.except(:parent) : options.merge(parent: rest), &block)
    end

    # ActiveAdmin checks only direct children, so a top item would not be
    # marked current for a page two levels below it.
    def current?(item, children: true)
      super || (children && self.children.values.any? { |child| child.current?(item) })
    end

    def items(context = nil)
      MenuCache.fetch(context, :items, self) { super }
    end
  end

  # ActiveAdmin asks an item for its `if:`, URL and label again at each menu
  # level and in each sort comparison, and the theme renders the menu twice. A
  # view that called active_admin_theme_menu_items keeps the first answer, so
  # it lives for one request.
  module MenuCache
    IVAR = :@active_admin_theme_menu_cache

    def self.start(view)
      view.instance_variable_set(IVAR, Hash.new { |hash, name| hash[name] = {}.compare_by_identity }) unless view.instance_variable_get(IVAR)
    end

    def self.fetch(context, name, item)
      cache = context.instance_variable_get(IVAR)
      return yield unless cache

      values = cache[name]
      values.key?(item) ? values[item] : (values[item] = yield)
    end

    def label(context = nil)
      MenuCache.fetch(context, :label, self) { super }
    end

    def url(context = nil)
      MenuCache.fetch(context, :url, self) { super }
    end
  end
end

ActiveAdmin::Menu.prepend(ActiveAdminTheme::NestedMenu)
ActiveAdmin::MenuItem.prepend(ActiveAdminTheme::NestedMenu, ActiveAdminTheme::MenuCache)
