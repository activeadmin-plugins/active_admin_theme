module ActiveAdminTheme
  # ActiveAdmin 3's `batch_action form:` on ActiveAdmin 4, which replaced it
  # with a partial holding a modal. The fields become a confirm_dialog whose
  # form carries data-batch-action-form, so ActiveAdmin 4's batch script
  # submits it and the block gets the values as `inputs`, keyed as in
  # ActiveAdmin 3. A `confirm:` on the action becomes the dialog title.
  #
  # `remote_form: :name` names a POST collection_action that renders the
  # fields when the dialog opens (ActiveAdminTheme::RemoteBatchForm); the
  # block then gets every field as a nested hash. `dialog: :wide`, `:fit` or a
  # class name sets the width of either dialog.
  module BatchActionForm
    # ActiveAdmin 3 input types and the confirm_dialog field types they map to.
    FIELD_TYPES = {"text" => :string, "number" => :number, "textarea" => :text, "datepicker" => :date, "checkbox" => :boolean}.freeze

    # The `dialog:` sizes and the panel classes that set them.
    DIALOG_CLASSES = {wide: "aat-confirm-panel-wide", fit: "aat-confirm-panel-fit"}.freeze

    def confirm
      dialog? ? nil : super
    end

    def partial
      dialog? ? Modal.new(self) : super
    end

    def link_html_options
      return super unless dialog?

      # No data-modal-show: active_admin_theme/confirm_dialog opens the dialog
      # after a cancelable "aat:batch-form:open" event.
      super.merge("data-modal-target": form_dialog_id, "data-aat-batch-form": form_dialog_id)
    end

    # As in ActiveAdmin 3, the block gets only the form's own keys, with
    # indifferent access. A Proc form runs in a view again to name them.
    def block
      original = super
      return proc { |selection, inputs| instance_exec(selection, inputs.with_indifferent_access, &original) } if remote_form
      return original unless form_inputs

      form = form_inputs
      proc do |selection, inputs|
        keys = helpers.render_in_context(view_context, form).to_h.keys.map(&:to_s)
        # A script may have made a field multiple and named it `key[]`.
        keys += keys.map { |key| "#{key}[]" }
        instance_exec(selection, inputs.with_indifferent_access.slice(*keys), &original)
      end
    end

    # The `form:` option: a Hash of name => type, or a Proc run in the view that returns one.
    def form_inputs
      @options[:form]
    end

    # The `remote_form:` option: the name of the collection_action that renders the fields.
    def remote_form
      @options[:remote_form]
    end

    def dialog?
      form_inputs || remote_form
    end

    # The panel class of the `dialog:` option: a size from DIALOG_CLASSES, or
    # the app's own class name.
    def dialog_class
      size = @options[:dialog]
      return size if size.nil? || size.is_a?(String)

      DIALOG_CLASSES.fetch(size) { raise ArgumentError, "batch_action dialog: takes #{DIALOG_CLASSES.keys.map(&:inspect).join(" or ")}, or a class name, not #{size.inspect}" }
    end

    # The confirmation text, which the dialog shows as its title.
    def form_title
      (@confirm == true) ? ActiveAdmin::BatchAction::DEFAULT_CONFIRM_MESSAGE : @confirm
    end

    def form_dialog_id
      "batch-action-form-#{sym.to_s.parameterize}"
    end

    # Renders the dialog where ActiveAdmin renders a batch action's partial.
    class Modal
      def initialize(batch_action)
        @batch_action = batch_action
      end

      def render_in(view, &)
        action = @batch_action
        options = {
          title: view.render_or_call_method_or_proc_on(view, action.form_title).presence || menu_label(view, action),
          id: action.form_dialog_id, trigger: false, url: "#", method: :get, form_html: {"data-batch-action-form": ""},
          panel_class: action.dialog_class
        }
        if action.remote_form
          options[:form_html].merge!(remote_attributes(view, action))
        else
          options[:fields] = fields(view.render_in_context(view, action.form_inputs))
        end
        Arbre::Context.new({}, view) { confirm_dialog(options) }.to_s
      end

      private

      # The form action's URL and the texts the script shows while it loads.
      def remote_attributes(view, action)
        text = ->(key, default) { I18n.t("active_admin_theme.batch_form.#{key}", default: default) }
        {"data-aat-remote-form": view.url_for(action: action.remote_form, only_path: true),
         "data-aat-loading-text": text.call(:loading, "Loading…"),
         "data-aat-failed-text": text.call(:failed, "The form did not load."),
         "data-aat-retry-text": text.call(:retry, "Retry")}
      end

      def menu_label(view, action)
        title = view.render_or_call_method_or_proc_on(view, action.title)
        I18n.t("active_admin.batch_actions.action_label", title: I18n.t("active_admin.batch_actions.labels.#{action.sym}", default: title))
      end

      # ActiveAdmin 3 used each key as the input name and, with its first
      # letter capitalized, as the label.
      def fields(inputs)
        inputs.to_h.map do |name, type|
          name = name.to_s
          field = {name: name, label: name.sub(/\A./, &:upcase)}
          next field.merge(as: :select, collection: type, include_blank: false) if type.is_a?(Array)

          as = FIELD_TYPES.fetch(type.to_s) { raise ArgumentError, "batch_action form: unsupported input type {#{name}: #{type.inspect}}" }
          # ActiveAdmin 3 sent "on" for a ticked box and nothing for an unticked one.
          as == :boolean ? field.merge(as: as, checked_value: "on", unchecked_value: nil) : field.merge(as: as)
        end
      end
    end
  end
end

# ActiveAdmin defines BatchAction in its own before_load hook, which runs first.
ActiveAdmin.before_load { ActiveAdmin::BatchAction.prepend(ActiveAdminTheme::BatchActionForm) }
