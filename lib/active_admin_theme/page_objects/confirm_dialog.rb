module ActiveAdminTheme
  module PageObjects
    # Raised by ConfirmDialog#confirm when a remote batch form answers with an
    # error, such as its form action's 422 message.
    class DialogError < StandardError; end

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
      # id or name, as Capybara's `fill_in` finds it. In a remote batch form a
      # Symbol or an Array names the input: `:note` is
      # batch_action_inputs[note] and `[:rates, 41, :rate]` is
      # batch_action_inputs[rates][41][rate].
      def fill(values)
        values.each { |locator, value| set_control(field(locator), value) }
        self
      end

      # The input, select or textarea of the field labelled +locator+, of the
      # body control whose label, id or name is +locator+, or of the remote
      # batch form input that a Symbol or an Array names.
      # @return [Capybara::Node::Element]
      def field(locator)
        ConfirmDialog.field_in(modal, locator)
      end

      # The group of a remote batch form whose legend reads +legend+, to fill
      # or read its fields only. With a block, yields it and returns the block's value.
      # @return [Group]
      def within_group(legend)
        node = modal.find(:css, "fieldset.inputs", visible: true) do |fieldset|
          title = fieldset.first(:css, ":scope > legend.fieldset-title", minimum: 0, wait: false)
          title && same_text?(title.text, legend.to_s)
        end
        group = Group.new(node)
        block_given? ? yield(group) : group
      end

      # A group of a remote batch form's fields (#within_group).
      class Group
        def initialize(node)
          @node = node
        end

        # Sets the group's fields as ConfirmDialog#fill does.
        def fill(values)
          values.each { |locator, value| ConfirmDialog.set_control(field(locator), value) }
          self
        end

        # The group's field, found as ConfirmDialog#field finds it.
        def field(locator)
          ConfirmDialog.field_in(@node, locator)
        end

        # The labels of the group's fields in document order.
        # @return [Array<String>]
        def field_labels
          @node.all(:css, "label.label").map { |label| label.text.delete_suffix("*").strip }
        end
      end

      # A field of +scope+ by label, or by input name for a Symbol or an Array.
      def self.field_in(scope, locator)
        if locator.is_a?(Symbol) || locator.is_a?(Array)
          path = Array(locator).map { |part| "[#{part}]" }.join
          return scope.find(:css, %([name="batch_action_inputs#{path}"]:not([type=hidden])))
        end

        own = scope.first(:active_admin, :confirm_dialog_field, minimum: 0, wait: false) do |node|
          ActiveAdminPageObjects.same_text?(node.find("label").text, locator.to_s)
        end
        own ? own.find("input:not([type=hidden]), select, textarea", match: :first) : scope.find(:field, locator.to_s)
      end

      # Sets +control+: the option text for a select, else Capybara's set.
      def self.set_control(control, value)
        if control.tag_name == "select"
          Array(value).each { |text| control.select(text.to_s) }
        else
          control.set(value)
        end
      end

      # Waits for the confirm button to be enabled, then clicks it, which
      # submits the dialog's form. The browser keeps the dialog open while a
      # required field is empty; +validate: false+ skips that check, so the
      # server's own check runs.
      #
      # A remote batch form's dialog may check its inputs on the server first:
      # #confirm then waits until the dialog closes, and raises DialogError
      # with the message when the server answers with an error.
      def confirm(validate: true)
        button = enabled_button(:confirm_dialog_submit)
        session = button.session
        session.execute_script("arguments[0].form.noValidate = true", button) unless validate
        remote = button.matches_css?("form[data-aat-remote-form] *", wait: false)
        # An error left from an earlier answer does not count.
        session.execute_script("arguments[0].form.querySelectorAll('.aat-batch-form-error').forEach((e) => e.setAttribute('data-aat-seen', ''))", button) if remote
        id = dialog_id
        button.click
        wait_for_answer(session, id) if remote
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
        ConfirmDialog.set_control(control, value)
      end

      # Waits until the dialog is closed or shows a new error, which it raises.
      def wait_for_answer(session, id)
        root_element.synchronize do
          next if session.has_no_css?("##{id}.flex", wait: false)

          error = session.first(:css, "##{id} form:not([aria-busy]) .aat-batch-form-error:not([data-aat-seen])", minimum: 0, wait: false)
          raise DialogError, error.text.strip if error

          raise Capybara::ExpectationNotMet, "dialog #{id} is still open"
        end
      end
    end
  end
end
