# An index with an action-item dropdown whose items hang over the table
# toolbar, which the batch actions render (test/layout_test.rb).
ActiveAdmin.register Order, as: "MenuOrder" do
  menu false
  config.batch_actions = true

  filter :status, as: :select, collection: Order::STATUSES

  action_item :new_export, only: :index do
    dropdown_menu_tag "New export", id: "new-export" do
      item "CSV", "/admin/dropdown_menu/echo?to=csv"
      item "XML", "/admin/dropdown_menu/echo?to=xml"
      item "JSON", "/admin/dropdown_menu/echo?to=json"
      item "PDF", "/admin/dropdown_menu/echo?to=pdf"
    end
  end

  index do
    selectable_column
    id_column
    column :reference
    column :status
  end
end
