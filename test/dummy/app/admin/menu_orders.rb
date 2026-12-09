# An index with an action-item dropdown whose items hang over the table
# toolbar, which the batch actions render, a confirm dialog, a table in a cell
# and the columns chooser (test/layout_test.rb).
ActiveAdmin.register Order, as: "MenuOrder" do
  menu false
  config.batch_actions = true

  filter :status, as: :select, collection: Order::STATUSES

  # ?flash=1 shows flash messages under the title bar.
  controller do
    before_action(only: :index) do
      flash.now[:notice] = "Export queued" if params[:flash]
      flash.now[:alert] = "Another export is running" if params[:flash]
    end
  end

  action_item :new_export, only: :index do
    dropdown_menu_tag "New export", id: "new-export" do
      item "CSV", "/admin/dropdown_menu/echo?to=csv"
      item "XML", "/admin/dropdown_menu/echo?to=xml"
      item "JSON", "/admin/dropdown_menu/echo?to=json"
      item "PDF", "/admin/dropdown_menu/echo?to=pdf"
    end
  end

  action_item :purge, only: :index do
    confirm_dialog_tag "Purge exports", id: "purge-exports", title: "Purge exports?", url: "/admin/confirm_dialog/echo",
                                        class: "action-item-button"
  end

  index column_chooser: true do
    selectable_column
    id_column
    column :reference
    column :status
    # A table in a cell keeps its own header: only the index header sticks.
    column("Lines") { |order| table_for [order.reference], class: "nested-lines" do column("Line") { |line| line } end }
  end
end
