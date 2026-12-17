module ActiveAdminTheme
  module PageObjects
    # Prepended into the gem's SelectControl: every select field and filter
    # drives the Tom Select widget when its select has one, and the native
    # select otherwise (`tom_select: false`, or the script not loaded).
    module TomSelectControl
      private

      # The widget hides its select; a select without a widget is found too.
      def native_select_visibility
        :all
      end

      def tom_select?(scope)
        scope.has_css?(sel(:searchable_select), wait: false)
      end

      # True when the options come from an endpoint.
      def remote_select?(scope)
        scope.has_css?("select[data-searchable-select-url]", visible: :all, wait: false)
      end

      def choose_option(scope, label, search: nil, exact: true)
        return super(scope, label) unless tom_select?(scope)

        pick_option(scope, label, search: search, exact: exact)
      end

      # Picks the option labelled +label+. In a select that loads its options
      # the label is typed first; +search+ is another text to type, or false.
      # With `exact: false` +label+ is a part of the label, typed first too,
      # and must be in one option only.
      # @return [String] the label of the option picked
      def pick_option(scope, label, search: nil, exact: true)
        dropdown = open_dropdown(scope)
        text = search.nil? ? default_search(scope, dropdown, label, exact) : search
        type_search(scope, text) if text
        # A reply still on its way would redraw the options under the click.
        scope.assert_no_selector(sel(:searchable_select_loading))
        option = dropdown.find(sel(:searchable_select_option), **(exact ? {exact_text: label} : {text: label, match: :one}))
        label = option.text.strip
        option.click
        scope.assert_selector(sel(:searchable_select_item)) { |item| item_label(item) == label }
        close_dropdown(scope)
        label
      end

      # The text typed when the spec gives none. A select with `min_chars: 0`
      # lists its first page on open, and its server search may not match a
      # whole label, so a label on that page is picked without typing.
      def default_search(scope, dropdown, label, exact)
        return label unless exact
        return nil unless remote_select?(scope)

        listed_on_open?(scope) && listed?(scope, dropdown, label) ? nil : label
      end

      # True when the widget loads with an empty search: `min_chars: 0` on the
      # select, or ActiveAdminTheme.searchable_select_min_chars = 0.
      LISTS_ON_OPEN = "(s => !!(s.tomselect && s.tomselect.settings.shouldLoad && s.tomselect.settings.shouldLoad('')))(arguments[0])".freeze

      def listed_on_open?(scope)
        select = native_select(scope)
        select.session.evaluate_script(LISTS_ON_OPEN, select)
      end

      # Waits for the first page, then looks for +label+ on it.
      def listed?(scope, dropdown, label)
        return false unless dropdown.has_css?(sel(:searchable_select_option))

        scope.assert_no_selector(sel(:searchable_select_loading))
        dropdown.has_css?(sel(:searchable_select_option), exact_text: label, wait: false)
      end

      # A dependent select is rebuilt, and disabled for a while, when its
      # parent changes: a click that opened nothing is made again.
      def open_dropdown(scope)
        dropdown = sel(:searchable_select_dropdown)
        await_ready(scope)
        timer = Capybara::Helpers.timer(expire_in: Capybara.default_max_wait_time)
        until scope.has_css?(dropdown, visible: true, wait: false)
          click_control(scope)
          break if scope.has_css?(dropdown, visible: true, wait: 0.5) || timer.expired?
        end
        scope.find(dropdown, visible: true, wait: false)
      end

      def click_control(scope)
        scope.find(sel(:searchable_select_enabled_control), wait: 0.5).click
      rescue Capybara::ElementNotFound, *scope.session.driver.invalid_element_errors
        nil
      end

      def ready_select?(scope)
        scope.has_no_css?(sel(:searchable_select_not_ready), visible: :all, wait: false)
      end

      def await_ready(scope, **options)
        scope.assert_no_selector(sel(:searchable_select_not_ready), visible: :all, **options)
      end

      # A multiple select keeps its dropdown open after a pick, and it then
      # covers what a spec clicks next, such as the filters' submit button.
      # Tom Select's own blur closes it whatever element has the focus.
      def close_dropdown(scope)
        select = native_select(scope)
        select.session.execute_script("arguments[0].tomselect && arguments[0].tomselect.blur()", select)
        scope.assert_no_selector(sel(:searchable_select_dropdown), visible: true)
      end

      def search_input(scope)
        scope.find(sel(:searchable_select_search), match: :first)
      end

      # Types +text+ and waits until Tom Select has filtered for it. With a long
      # list the dropdown input gets the focus late and Tom Select can clear it,
      # so the text is typed again once, after the input's old value, if it got
      # lost.
      # Replaces the text in the search box with +text+.
      def type_search(scope, text)
        input = search_input(scope)
        clear_search(input) unless input.value.to_s.empty?
        await_focus(input)
        send_text(input, text)
        unless input.value.to_s == text
          clear_search(input)
          await_focus(input)
          send_text(input, text)
        end
        await_filtered(scope)
      end

      def clear_search(input)
        input.session.execute_script("arguments[0].value = ''; arguments[0].dispatchEvent(new Event('input', {bubbles: true}))", input)
      end

      # Cuprite 0.17 and older click a focused input before they type, and that
      # click closes an open multiple select. The keyboard types without one.
      def send_text(input, text)
        keyboard = driver_keyboard(input.session.driver)
        if keyboard && focused?(input)
          keyboard.type(text)
        else
          input.send_keys(text)
        end
      end

      def focused?(input)
        input.session.evaluate_script("document.activeElement === arguments[0]", input)
      end

      def await_focus(input, wait: 1)
        timer = Capybara::Helpers.timer(expire_in: wait)
        sleep 0.05 until focused?(input) || timer.expired?
      end

      # Tom Select filters a moment after the last keystroke and keeps the
      # query it filtered for in lastQuery.
      FILTERED = "(s => !s.tomselect || s.tomselect.lastQuery === s.tomselect.inputValue())(arguments[0])".freeze

      def await_filtered(scope)
        select = native_select(scope)
        timer = Capybara::Helpers.timer(expire_in: Capybara.default_max_wait_time)
        sleep 0.05 until select.session.evaluate_script(FILTERED, select) || timer.expired?
      end

      def driver_keyboard(driver)
        browser = driver.browser if driver.respond_to?(:browser)
        keyboard = browser.keyboard if browser.respond_to?(:keyboard)
        keyboard if keyboard.respond_to?(:type)
      end

      # Tom Select's remove_button plugin appends a link to each item, and its
      # "×" is part of the item's text.
      def item_label(item)
        remove = item.all(sel(:searchable_select_item_remove), wait: false).map(&:text).join
        item.text.delete_suffix(remove).strip
      end
    end

    # The extra API of a Tom Select widget: searching, the dropdown's options
    # and messages, creating an option, removing items. SearchableSelectField
    # and SearchableSelectFilter include it. Needs a JavaScript driver.
    module SearchableSelect
      # Opens the dropdown, e.g. before `has_option?`.
      def open
        open_dropdown(root_element)
        self
      end

      # Closes the dropdown and takes the focus off the widget.
      def close
        close_dropdown(root_element)
        self
      end

      # True when the dropdown is open. Does not wait.
      def open?
        root_element.has_css?(sel(:searchable_select_dropdown), visible: true, wait: false)
      end

      # True when the select is not loading its options, and no select it
      # depends on is. Does not wait.
      def ready?
        ready_select?(root_element)
      end

      # Waits until the select has loaded its options and made its automatic
      # pick, e.g. after its parent changed. Takes Capybara's `wait:`.
      def wait_until_ready(**options)
        await_ready(root_element, **options)
        self
      end

      # Opens the dropdown and types +text+ into its search box, in place of
      # any text already there.
      def search(text)
        open_dropdown(root_element)
        type_search(root_element, text)
        root_element.assert_no_selector(sel(:searchable_select_loading))
        self
      end

      # The option labels of the native select, without the blank option:
      # in a select that loads its options, those loaded so far, chosen or not.
      # Does not open the dropdown. Tom Select can leave a second copy of a
      # chosen option after a search, so each value counts once.
      # @return [Array<String>]
      def options
        nodes = native_select(root_element).all("option", visible: :all, wait: false)
        pairs = nodes.map { |option| [option.value.to_s, option.text(:all).strip] }.uniq(&:first)
        pairs.reject { |value, label| value.empty? || label.empty? }.map(&:last)
      end

      # The labels the dropdown offers now: the pages loaded so far for the
      # text searched. Opens the dropdown when it is closed.
      # @return [Array<String>]
      def dropdown_options
        dropdown = open_dropdown(root_element)
        dropdown.find(sel(:searchable_select_option), match: :first)
        option_labels(dropdown)
      end

      # Scrolls the open dropdown to its end and waits for the next page.
      # @return [Array<String>] the labels loaded so far
      def load_more
        dropdown = open_dropdown(root_element)
        loaded = option_labels(dropdown).size
        content = dropdown.find(sel(:searchable_select_dropdown_content))
        content.session.execute_script("arguments[0].scrollTop = arguments[0].scrollHeight", content)
        dropdown.assert_selector(sel(:searchable_select_option), minimum: loaded + 1)
        option_labels(dropdown)
      end

      # The message of the open dropdown: the hint to type more, "Loading...",
      # no results. Nil when it shows none.
      # @return [String, nil]
      def message
        open_dropdown(root_element).first(sel(:searchable_select_message), minimum: 0, wait: false)&.text&.strip
      end

      # True when the open dropdown shows the message +text+.
      def has_message?(text)
        root_element.has_css?(sel(:searchable_select_message), text: text)
      end

      # Types +text+ and presses Enter, which picks the option Tom Select
      # highlights, as a keyboard user does.
      def type(text)
        search(text)
        root_element.assert_selector(sel(:searchable_select_active_option), text: text)
        press_enter(root_element)
        close_dropdown(root_element)
        self
      end

      # Types +text+ and picks the entry that adds it as a new option. For a
      # select with `tom_select: {create: true}`.
      def create_option(text)
        dropdown = open_dropdown(root_element)
        type_search(root_element, text)
        dropdown.find(sel(:searchable_select_create), text: text).click
        root_element.assert_selector(sel(:searchable_select_item)) { |item| item_label(item) == text }
        close_dropdown(root_element)
      end

      # True when the open dropdown offers exactly these +labels+, in any
      # order, now or within the wait time. Opens the dropdown and leaves it
      # open, so call #search first to narrow the list.
      def has_options?(*labels, wait: Capybara.default_max_wait_time)
        wanted = labels.flatten.map { |label| label.to_s.strip }.sort
        dropdown = open_dropdown(root_element)
        eventually(wait: wait) { option_labels(dropdown).sort == wanted }
      end

      # Waits until the open dropdown no longer offers exactly these +labels+.
      def has_no_options?(*labels, wait: Capybara.default_max_wait_time)
        wanted = labels.flatten.map { |label| label.to_s.strip }.sort
        dropdown = open_dropdown(root_element)
        eventually(wait: wait) { option_labels(dropdown).sort != wanted }
      end

      # True when the open dropdown shows its "no results" message and offers
      # no option, whatever the message says. Opens the dropdown. Takes
      # Capybara's `wait:`.
      def has_no_results?(**options)
        open_dropdown(root_element)
        root_element.has_css?(sel(:searchable_select_no_results), **options) &&
          root_element.has_no_css?(sel(:searchable_select_option), **options)
      end

      # True when the open dropdown offers an option and no "no results"
      # message. Opens the dropdown. Takes Capybara's `wait:`.
      def has_results?(**options)
        open_dropdown(root_element)
        root_element.has_css?(sel(:searchable_select_option), **options) &&
          root_element.has_no_css?(sel(:searchable_select_no_results), **options)
      end

      # True when the open dropdown offers +label+. Call #open or #search first.
      def has_option?(label)
        option_offered?(root_element, label)
      end

      # Waits until the dropdown no longer offers +label+.
      def has_no_option?(label)
        option_not_offered?(root_element, label)
      end

      # True when the widget shows +label+ as chosen.
      def has_item?(label)
        chosen_item?(root_element, label)
      end

      # Waits until the widget no longer shows +label+ as chosen.
      def has_no_item?(label)
        no_chosen_item?(root_element, label)
      end

      # The labels of the chosen items, in the order the widget shows them.
      # @return [Array<String>]
      def chosen
        widget(root_element).all(sel(:searchable_select_item), wait: false).map { |item| item_label(item) }
      end

      # Removes the chosen item labelled +label+.
      def remove(label)
        item_node(label).find(sel(:searchable_select_item_remove)).click
        root_element.assert_no_selector(sel(:searchable_select_item)) { |node| item_label(node) == label }
        close_dropdown(root_element)
      end

      # Removes every chosen item.
      def clear
        chosen.each { |label| remove(label) }
      end

      # The placeholder text of the widget. A select without a search box
      # shows it from the control's data-placeholder attribute.
      # @return [String, nil]
      def placeholder
        node = widget(root_element)
        input = node.first(sel(:searchable_select_placeholder), visible: :all, minimum: 0, wait: false)
        input ? input[:placeholder] : node.find(sel(:searchable_select_control))["data-placeholder"]
      end

      # True when the select takes several values. Does not wait.
      def multiple?
        native_select(root_element).multiple?
      end

      private

      # Through the driver's keyboard when it has one: see type_search.
      def press_enter(scope)
        keyboard = driver_keyboard(scope.session.driver)
        keyboard ? keyboard.type(:enter) : search_input(scope).send_keys(:enter)
      end

      def widget(scope)
        scope.find(sel(:searchable_select))
      end

      def option_labels(dropdown)
        dropdown.all(sel(:searchable_select_option), wait: false).map { |option| option.text.strip }
      end

      def option_offered?(scope, label)
        scope.has_css?(sel(:searchable_select_option), exact_text: label)
      end

      def option_not_offered?(scope, label)
        scope.has_no_css?(sel(:searchable_select_option), exact_text: label)
      end

      def chosen_item?(scope, label)
        scope.has_css?(sel(:searchable_select_item)) { |item| item_label(item) == label }
      end

      def no_chosen_item?(scope, label)
        scope.has_no_css?(sel(:searchable_select_item)) { |item| item_label(item) == label }
      end

      def item_node(label)
        widget(root_element).find(sel(:searchable_select_item)) { |item| item_label(item) == label }
      end
    end

    # A `searchable_select` form input, or any select field with the widget.
    #
    #   form.field(:customer).fill("Customer 17")
    #   form.field(:customer).fill("Customer 17", search: "17")
    #   form.field(:customer).selected # => "Customer 17"
    class SearchableSelectField < ActiveAdminPageObjects::Form::SelectField
      include SearchableSelect

      # Picks the option labelled +label+. An Array picks each label of a
      # multiple select and removes the other items; nil removes every item.
      # +search+ is the text typed first: the label by default, false for none.
      # With `exact: false` +label+ is a part of the label of one option, which
      # is picked and its label returned; zero or several options raise.
      def fill(label, search: nil, exact: PageObjects.searchable_select_exact)
        return clear if label.nil?
        return fill_all(label.map(&:to_s), search, exact) if label.is_a?(Array)

        choose_option(root_element, label.to_s, search: search, exact: exact)
      end

      # Picks +option+, as `fill` does.
      def choose(option, search: nil, exact: PageObjects.searchable_select_exact)
        fill(option, search: search, exact: exact)
      end

      private

      # A part of a label cannot be compared with the chosen labels, so without
      # an exact match every item goes and each label is picked again.
      def fill_all(labels, search, exact)
        return clear.then { labels.map { |label| choose_option(root_element, label, search: search, exact: false) } } unless exact

        (chosen - labels).each { |label| remove(label) }
        (labels - chosen).each { |label| choose_option(root_element, label, search: search) }
      end

      # Tom Select adds inputs of its own to the wrapper; only the <select> tells the state.
      def control_states
        [native_select(root_element).disabled?]
      end
    end

    # A `searchable_select` filter, or any select filter with the widget.
    #
    #   filters.filter(:customer).select_option("Customer 17")
    #   filters.filter(:customer).has_item?("Customer 17")
    class SearchableSelectFilter < ActiveAdminPageObjects::SelectFilter
      include SearchableSelect

      # Picks the option labelled +label+. +search+ is the text typed first:
      # the label by default, false for none. With `exact: false` +label+ is a
      # part of the label of one option, which is picked and its label
      # returned; zero or several options raise.
      def select_option(label, search: nil, exact: PageObjects.searchable_select_exact)
        choose_option(root_element, label.to_s, search: search, exact: exact)
      end
    end
  end
end

ActiveAdminPageObjects::SelectControl.prepend(ActiveAdminTheme::PageObjects::TomSelectControl)

# `form.field(name)` and `filters.filter(name)` return these classes for an
# input rendered `as: :searchable_select`, whose wrapper carries that class.
ActiveAdminPageObjects.register_field_class("searchable_select", ActiveAdminTheme::PageObjects::SearchableSelectField)
ActiveAdminPageObjects.register_filter_class("searchable_select", ActiveAdminTheme::PageObjects::SearchableSelectFilter)
