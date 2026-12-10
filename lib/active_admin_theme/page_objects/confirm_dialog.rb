module ActiveAdminTheme
  module PageObjects
    # The `confirm_dialog` component: a trigger button and its modal form.
    # Needs a JavaScript driver.
    #
    #   dialog = page_object.confirm_dialog("Flag customer")
    #   dialog.open
    #   dialog.fill("Reason" => "Chargeback", "Notify customer" => true)
    #   dialog.confirm
    #
    # A dialog rendered with `trigger: false` is found by its id, and `open`
    # clicks the element of the page that points at it:
    #
    #   page_object.confirm_dialog(dialog: "reject-order").open
    class ConfirmDialog < Component
      selector_key :confirm_dialog

      class << self
        # The dialog inside +scope+ whose trigger button reads +trigger+
        # (case-insensitive), the one whose modal has the id +dialog+, or the
        # only dialog when both are nil.
        def find_in(scope, trigger = nil, dialog: nil, **options)
          return super(scope, **options) if trigger.nil? && dialog.nil?

          node = scope.find(*default_search_arguments, **options) do |root|
            next root.has_css?("#{ActiveAdminPageObjects.selector(:confirm_dialog_modal)}[id='#{dialog}']", visible: :all, wait: false) if dialog

            button = root.first(:active_admin, :confirm_dialog_trigger, minimum: 0, wait: false)
            button && ActiveAdminPageObjects.same_text?(button.text, trigger)
          end
          new(scope, node)
        end
      end

      # The text of the trigger button.
      # @return [String]
      def trigger_text
        trigger.text.strip
      end

      # The id of the modal.
      # @return [String]
      def dialog_id
        find(:active_admin, :confirm_dialog_modal, visible: :all)[:id]
      end

      # The button that opens the dialog: the component's own, or with
      # `trigger: false` the element of the page that points at the modal.
      def trigger
        own = first(:active_admin, :confirm_dialog_trigger, minimum: 0, wait: false)
        own || root_element.session.find("[data-modal-show='#{dialog_id}'], [data-modal-toggle='#{dialog_id}']")
      end

      # Clicks the trigger and waits for the dialog.
      def open
        trigger.click unless open?
        modal
        self
      end

      # The hidden fields of `params:`, by name.
      # @return [Hash{String => String}]
      def params
        all(:active_admin, :confirm_dialog_param, visible: :all, wait: false).to_h { |input| [input[:name], input.value] }
      end

      # True when the dialog is on screen. Does not wait.
      def open?
        has_css?(sel(:confirm_dialog_modal), visible: true, wait: false)
      end

      # True when the dialog is on screen.
      def has_open?(**options)
        has_css?(sel(:confirm_dialog_modal), visible: true, **options)
      end

      # Waits until the dialog is closed.
      def has_no_open?(**options)
        has_no_css?(sel(:confirm_dialog_modal), visible: true, **options)
      end

      # The dialog title.
      # @return [String]
      def title
        modal.find(:active_admin, :confirm_dialog_title).text.strip
      end

      # The dialog message, or nil when it has none.
      # @return [String, nil]
      def message
        modal.first(:active_admin, :confirm_dialog_message, minimum: 0, wait: false)&.text&.strip
      end

      # The error a remote batch form shows, such as its form action's 422
      # message, or nil when it shows none. Does not wait.
      # @return [String, nil]
      def error
        modal.first(:active_admin, :batch_form_error, minimum: 0, wait: false)&.text&.strip
      end

      # True when the dialog shows the error +text+.
      def has_error?(text, **options)
        modal.has_selector?(:active_admin, :batch_form_error, text: text, **options)
      end

      # The labels of the dialog fields in document order.
      # @return [Array<String>]
      def field_labels
        modal.all(:active_admin, :confirm_dialog_field, wait: false).map { |field| field.find("label").text.strip }
      end

      # Sets the fields by label: text for a string or text field, the option
      # text for a select (an array for a multiple select), true or false for a
      # boolean, a string or Date for a number or date field. A control of the
      # dialog body, which is not a `fields:` entry, is found by its label,
      # id or name, as Capybara's `fill_in` finds it.
      def fill(values)
        values.each { |locator, value| set_control(field(locator), value) }
        self
      end

      # The input, select or textarea of the field labelled +locator+, or of
      # the body control whose label, id or name is +locator+.
      # @return [Capybara::Node::Element]
      def field(locator)
        own = modal.first(:active_admin, :confirm_dialog_field, minimum: 0, wait: false) do |node|
          same_text?(node.find("label").text, locator.to_s)
        end
        own ? own.find("input:not([type=hidden]), select, textarea", match: :first) : modal.find(:field, locator.to_s)
      end

      # Waits for the confirm button to be enabled, then clicks it, which
      # submits the dialog's form. The browser keeps the dialog open while a
      # required field is empty; +validate: false+ skips that check, so the
      # server's own check runs.
      def confirm(validate: true)
        button = enabled_button(:confirm_dialog_submit)
        button.session.execute_script("arguments[0].form.noValidate = true", button) unless validate
        button.click
      end

      # Waits for the cancel button to be enabled, clicks it, and waits for
      # the dialog to close.
      def cancel
        enabled_button(:confirm_dialog_cancel).click
        has_no_open?
      end

      private

      def modal
        find(:active_admin, :confirm_dialog_modal, visible: true)
      end

      # A dialog can enable its buttons after async content loads.
      def enabled_button(key)
        modal.find(:css, "#{sel(key)}:not(:disabled)")
      end

      def set_control(control, value)
        if control.tag_name == "select"
          Array(value).each { |text| control.select(text.to_s) }
        else
          control.set(value)
        end
      end
    end
  end
end
