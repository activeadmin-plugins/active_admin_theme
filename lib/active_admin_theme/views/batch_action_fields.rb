module ActiveAdminTheme
  module Views
    # The fields of a remote batch action form (render_batch_action_form): an
    # ActiveAdmin form with no <form> tag, as it goes into the dialog's form.
    # Field names sit under batch_action_inputs[...].
    class BatchActionFields < ActiveAdmin::Views::ActiveAdminForm
      builder_method :batch_action_fields

      def build(options = {}, &block)
        super(:batch_action_inputs, {url: "#"}, &block)
        @opening_tag = %(<div class="aat-batch-form-fields" data-aat-batch-form-fields#{" data-aat-validate" if options[:validate]}>)
        @closing_tag = "</div>"
      end

      # Fields for one record, named batch_action_inputs[UNDER][KEY][FIELD],
      # with KEY from batch_action_key.
      def record_inputs(record, under:, &block)
        key = helpers.batch_action_key(record)
        raise ArgumentError, "batch action key #{key.inspect} contains [ or ]: override batch_action_key" if key.match?(/[\[\]]/)

        inputs(for: [under, nil], for_options: {index: key}, class: "inputs aat-batch-form-record", &block)
      end
    end
  end
end
