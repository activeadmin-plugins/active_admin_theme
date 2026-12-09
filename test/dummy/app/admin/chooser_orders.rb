# The columns chooser beside a layout columns block, with an unsortable id
# column and two columns of the same title (test/layout_test.rb).
ActiveAdmin.register Order, as: "ChooserOrder" do
  menu false
  config.batch_actions = false
  config.filters = false

  sidebar "Layout", only: :index do
    columns do
      column { para "Left" }
      column { para "Right" }
    end
  end

  index column_chooser: true do
    id_column sortable: false
    column :status
    column("Status") { |order| order.status.upcase }
    column :reference
  end
end
