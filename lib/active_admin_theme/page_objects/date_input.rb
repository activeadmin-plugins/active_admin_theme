module ActiveAdminTheme
  module PageObjects
    # An ISO date or datetime input of active_admin_theme/date_input: a text
    # field marked data-aat-date in span.aat-date-input, next to a hidden
    # native input that holds the limits. A spec reads them here, without
    # `visible: :all`.
    #
    #   date = DateInput.find_in(form.field(:due_on))
    #   date = DateInput.of(page.find(".expires-at"))
    #   date.min # => "2026-12-17"
    #   date.fill(Date.new(2026, 12, 31))
    class DateInput < Component
      selector_key :date_input_wrapper

      class << self
        # The date input whose text field is +input+.
        def of(input)
          new(input, input.ancestor(:active_admin, :date_input_wrapper))
        end
      end

      # The text field that the user types into.
      # @return [Capybara::Node::Element]
      def field
        find(:active_admin, :date_input_field)
      end

      # The text shown, such as "2026-12-17" or "2026-12-17 14:30".
      # @return [String]
      def value
        field.value.to_s
      end

      # "date" or "datetime-local".
      # @return [String]
      def type
        field["data-aat-date"]
      end

      def datetime?
        type == "datetime-local"
      end

      # The earliest value allowed, in the native format, or nil.
      # @return [String, nil]
      def min
        native_attribute(:min)
      end

      # The latest value allowed, in the native format, or nil.
      # @return [String, nil]
      def max
        native_attribute(:max)
      end

      # The step in days or seconds, as written, or nil.
      # @return [String, nil]
      def step
        native_attribute(:step)
      end

      # Types +value+: a Date, a Time, or text such as "2026-12-17".
      def fill(value)
        set_text(field, value.nil? ? "" : value)
        self
      end

      # True when the theme marks the field invalid. Does not wait.
      def invalid?
        field["aria-invalid"] == "true"
      end

      # The message the browser shows for the field, or nil when it is valid.
      # Needs a JavaScript driver.
      # @return [String, nil]
      def validation_message
        text = field.session.evaluate_script("arguments[0].validationMessage", field).to_s
        text.empty? ? nil : text
      end

      private

      def native
        find(:active_admin, :date_input_native, visible: :all)
      end

      def native_attribute(name)
        text = native[name].to_s
        text.empty? ? nil : text
      end
    end
  end
end
