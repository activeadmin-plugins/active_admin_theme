# Batch actions whose form the server renders when the dialog opens
# (`remote_form:`, test/remote_batch_form_test.rb). Each action echoes the
# selected keys and its inputs in a flash notice.
ActiveAdmin.register Order, as: "RemoteBatchOrder" do
  menu false
  config.batch_actions = true
  batch_action :destroy, false
  filter :status, as: :select, collection: Order::STATUSES

  # One field for every order. Orders of more than one status get an error.
  batch_action :set_status, remote_form: :set_status_form, confirm: "Set status" do |ids, inputs|
    redirect_to collection_path, notice: "set_status #{ids.sort.join(",")} #{inputs.to_json} #{inputs[:status]}"
  end

  collection_action :set_status_form, method: :post do
    orders = batch_action_records
    statuses = orders.map(&:status).uniq
    next batch_action_form_error("Pick orders of one status.") if statuses.size > 1

    render_batch_action_form do |f|
      f.input :status, as: :select, collection: Order::STATUSES - statuses, include_blank: false
      f.input :note, required: false
    end
  end

  # A searchable select first: the dialog focuses its control.
  batch_action :assign, remote_form: :assign_form, confirm: "Assign orders" do |ids, inputs|
    redirect_to collection_path, notice: "assign #{ids.sort.join(",")} #{inputs.to_json}"
  end

  collection_action :assign_form, method: :post do
    render_batch_action_form do |f|
      f.input :status, as: :select, collection: Order::STATUSES, include_blank: false, input_html: {data: {tom_select: {}}}
      f.input :note, required: false
    end
  end

  # A reference per order, grouped by status, checked on the server before the batch runs.
  batch_action :rename, remote_form: :rename_form, confirm: "Rename orders" do |ids, inputs|
    redirect_to collection_path, notice: "rename #{ids.sort.join(",")} #{inputs.to_json}"
  end

  collection_action :rename_form, method: :post do
    orders = batch_action_records
    if (inputs = batch_action_inputs)
      blank = orders.select { |order| inputs.dig(:references, batch_action_key(order), :reference).blank? }
      next batch_action_form_error("Reference is blank for: #{blank.map(&:reference).join(", ")}") if blank.any?
      next batch_action_form_valid
    end

    render_batch_action_form(validate: true) do |f|
      f.input :prefix, required: false
      f.input :tags, as: :check_boxes, collection: %w[urgent late], required: false
      orders.group_by(&:status).each do |status, group|
        f.inputs status.capitalize do
          group.each do |order|
            f.record_inputs(order, under: :references) do |r|
              r.input :reference, label: "Order #{order.id}", input_html: {value: order.reference}
            end
          end
        end
      end
    end
  end

  # Three fields per order side by side, in a wide dialog.
  batch_action :reprice, remote_form: :reprice_form, dialog: :wide, confirm: "Reprice orders" do |ids, inputs|
    redirect_to collection_path, notice: "reprice #{ids.sort.join(",")} #{inputs.to_json}"
  end

  collection_action :reprice_form, method: :post do
    orders = batch_action_records
    render_batch_action_form do |f|
      orders.each do |order|
        f.record_inputs(order, under: :prices) do |r|
          r.input :reference, label: "Order #{order.id}", input_html: {value: order.reference}
          r.input :price, as: :number, label: "Price", input_html: {value: "9.99", step: "0.01"}
          r.input :status, as: :select, label: "Status", collection: Order::STATUSES, selected: order.status, include_blank: false
        end
      end
    end
  end

  # Fails on the server, so the dialog shows its load error.
  batch_action :broken, remote_form: :broken_form do |ids|
    redirect_to collection_path, notice: "broken #{ids.sort.join(",")}"
  end

  collection_action :broken_form, method: :post do
    head :internal_server_error
  end

  index do
    selectable_column
    id_column
    column :reference
    column :status
  end
end

# Rows keyed by the reference column, with the app's own key and finder.
ActiveAdmin.register Order, as: "KeyedBatchOrder" do
  menu false
  config.batch_actions = true
  config.filters = false
  batch_action :destroy, false

  controller do
    def batch_action_key(order) = order.reference

    def batch_action_find(scope, keys) = scope.where(reference: keys)
  end

  batch_action :note, remote_form: :note_form do |ids, inputs|
    redirect_to collection_path, notice: "note #{ids.sort.join(",")} #{inputs.to_json}"
  end

  collection_action :note_form, method: :post do
    orders = batch_action_records
    render_batch_action_form do |f|
      orders.each do |order|
        f.record_inputs(order, under: :notes) { |r| r.input :text, label: order.reference, required: false }
      end
    end
  end

  index do
    selectable_column
    column :reference
  end
end

# A composite primary key: the row key is "mcc_mnc".
ActiveAdmin.register NetworkCode, as: "RemoteBatchCode" do
  menu false
  config.batch_actions = true
  config.filters = false
  batch_action :destroy, false

  batch_action :rename, remote_form: :rename_form do |ids, inputs|
    redirect_to collection_path, notice: "rename #{ids.sort.join(",")} #{inputs.to_json}"
  end

  collection_action :rename_form, method: :post do
    codes = batch_action_records
    render_batch_action_form do |f|
      codes.each do |code|
        f.record_inputs(code, under: :names) { |r| r.input :name, label: code.code, input_html: {value: code.name} }
      end
    end
  end

  index do
    selectable_column
    column :mcc
    column :mnc
    column :name
  end
end
