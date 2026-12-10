require "json"

module ActiveAdminTheme
  # The server side of `batch_action remote_form: :name`. The dialog posts the
  # selected keys, and the index query, to that collection_action, which
  # renders the fields with render_batch_action_form. The action is checked as
  # any custom collection_action (:read); the batch action's `if:` is not.
  module RemoteBatchForm
    # Controller helpers for the form action, included in every resource controller.
    module Controller
      extend ActiveSupport::Concern

      included do
        helper_method :batch_action_key
      end

      # The posted row keys, as strings, in selection order.
      def batch_action_ids
        Array(params[:collection_selection]).map(&:to_s)
      end

      # The selected records from batch_action_collection, so scopes, filters
      # and the authorization scope apply, in selection order. Rows gone since
      # the page loaded are left out.
      def batch_action_records
        @batch_action_records ||= begin
          keys = batch_action_ids
          by_key = batch_action_find(batch_action_collection, keys).to_a.index_by { |record| batch_action_key(record) }
          keys.filter_map { |key| by_key[key] }
        end
      end

      # The row key the selection checkbox sends: the primary key, a composite
      # one joined with the model's param_delimiter. Override it together with
      # batch_action_find for any other key.
      def batch_action_key(record)
        id = record.id
        return id.to_s unless id.is_a?(Array)

        delimiter = record.class.param_delimiter
        parts = id.map(&:to_s)
        if parts.any? { |part| part.include?(delimiter) }
          raise ArgumentError, "#{record.class} key #{parts.inspect} contains #{delimiter.inspect}: " \
                               "override batch_action_key and batch_action_find in the resource's controller"
        end
        parts.join(delimiter)
      end

      # Finds the records for +keys+ in +scope+. Override with batch_action_key.
      def batch_action_find(scope, keys)
        primary_key = resource_class.primary_key
        return scope.where(primary_key => keys) unless primary_key.is_a?(Array)

        tuples = keys.map { |key| key.split(resource_class.param_delimiter, -1) }.select { |parts| parts.size == primary_key.size }
        scope.where(primary_key => tuples)
      end

      # The dialog's fields as a nested hash on the validation request, else nil.
      def batch_action_inputs
        raw = params[:batch_action_inputs]
        raw.present? ? JSON.parse(raw).with_indifferent_access : nil
      end

      # Renders the fields with ActiveAdmin's form DSL. With validate: true the
      # dialog posts the inputs here again before the batch action runs.
      def render_batch_action_form(validate: false, &block)
        html = Arbre::Context.new({}, view_context) { batch_action_fields(validate: validate, &block) }.to_s
        render html: html.html_safe, layout: false
      end

      # The dialog shows +message+, keeps the fields and does not submit.
      def batch_action_form_error(message)
        render plain: message.to_s, status: 422
      end

      # The validation passed: the batch action runs.
      def batch_action_form_valid
        head :no_content
      end
    end

    # The row checkbox sends batch_action_key, not resource.id, which is an
    # array for a composite primary key.
    module SelectionCell
      def build(resource)
        super
        key = helpers.respond_to?(:batch_action_key) ? helpers.batch_action_key(resource) : resource.id.to_s
        checkbox = children.last
        checkbox.set_attribute(:value, key)
        checkbox.set_attribute(:id, "batch_action_item_#{key}") if resource.id.is_a?(Array)
      end
    end
  end
end

# Before any resource registers, so every resource controller has the helpers.
ActiveAdmin.before_load do
  ActiveAdmin::ResourceController.include(ActiveAdminTheme::RemoteBatchForm::Controller)
  ActiveAdmin::BatchActions::ResourceSelectionCell.prepend(ActiveAdminTheme::RemoteBatchForm::SelectionCell)
end
