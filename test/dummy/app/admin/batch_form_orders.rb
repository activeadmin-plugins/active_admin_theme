# Batch actions with ActiveAdmin 3's `form:` option, which the theme renders as
# a confirm_dialog (test/batch_action_form_test.rb). Each action echoes the
# selected ids and its inputs in a flash notice.
ActiveAdmin.register Order, as: "BatchFormOrder" do
  menu false
  config.batch_actions = true
  config.filters = false

  # ?flash=1 shows flash messages under the title bar.
  controller do
    before_action(only: :index) do
      flash.now[:notice] = "Export queued" if params[:flash]
      flash.now[:alert] = "Another export is running" if params[:flash]
    end
  end

  batch_action :flag, confirm: "Flag the selected orders?", form: {
    "Reason" => :text,
    "notes" => :textarea,
    "Items" => :number,
    "Due on" => :datepicker,
    "Notify buyer" => :checkbox,
    "kind" => [["Fraud", "fraud"], ["Other", "other"]]
  } do |ids, inputs|
    redirect_to collection_path, notice: "flag #{ids.sort.join(",")} #{inputs.to_json}"
  end

  # More fields than a window holds: the dialog body scrolls.
  batch_action :survey, form: (1..20).to_h { |n| ["Answer #{n}", :text] } do |ids, inputs|
    redirect_to collection_path, notice: "survey #{ids.sort.join(",")} #{inputs.compact_blank.to_json}"
  end

  # dialog: :fit grows to its widest field, here a select with long options.
  batch_action :template, dialog: :fit, form: {
    "Template" => [["Daylight saving: last Sunday of March 01:00 UTC to last Sunday of October 01:00 UTC, for the European Union", "eu"],
      ["Daylight saving: second Sunday of March 02:00 local to first Sunday of November 02:00 local", "us"]]
  } do |ids, inputs|
    redirect_to collection_path, notice: "template #{ids.sort.join(",")} #{inputs.to_json}"
  end

  # dialog: with a class name: the app sets the width in its own CSS.
  batch_action :memo, dialog: "demo-memo-dialog", form: {"Memo" => :textarea} do |ids, inputs|
    redirect_to collection_path, notice: "memo #{ids.sort.join(",")} #{inputs.to_json}"
  end

  # A confirmation and no fields (test/styled_confirm_test.rb).
  batch_action :archive, confirm: "Archive the selected orders?" do |ids|
    redirect_to collection_path, notice: "archive #{ids.sort.join(",")}"
  end

  # A Proc runs in the view, as in ActiveAdmin 3.
  batch_action :set_status, form: -> { {status: Order::STATUSES} } do |ids, inputs|
    redirect_to collection_path, notice: "set_status #{ids.sort.join(",")} #{inputs.to_json}"
  end

  # Symbol keys, an option with a nil value and a number (decimals allowed).
  batch_action :refund, form: {amount: :number, reason: [["None", nil], ["Damaged", "damaged"]]} do |ids, inputs|
    redirect_to collection_path, notice: "refund #{ids.sort.join(",")} #{inputs[:amount]} #{inputs.to_json}"
  end

  # ActiveAdmin 4's own format: a partial with a data-batch-action-form dialog.
  batch_action :tag, partial: "admin/batch_form_orders/tag_dialog",
    link_html_options: {"data-modal-target": "tag-orders", "data-modal-show": "tag-orders"} do |ids, inputs|
    redirect_to collection_path, notice: "tag #{ids.sort.join(",")} #{inputs.to_json}"
  end

  index do
    selectable_column
    id_column
    column :reference
    column :status
  end
end
