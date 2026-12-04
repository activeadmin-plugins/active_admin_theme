# An index with batch actions on but none shown and no scopes: ActiveAdmin
# still renders the toolbar, empty (test/form_look_test.rb). The edit form has
# a sidebar (test/layout_test.rb). Its index turns the columns chooser off.
ActiveAdmin.register Order, as: "QuietOrder" do
  menu false
  config.batch_actions = true
  batch_action :destroy, false
  batch_action(:flag, if: proc { false }) { |_ids| redirect_to collection_path }

  filter :status, as: :select, collection: Order::STATUSES
  permit_params :reference, :status

  sidebar "Help", only: :edit do
    para "The reference is printed on the label."
  end

  form do |f|
    f.inputs do
      f.input :reference
      f.input :status, as: :select, collection: Order::STATUSES
    end
    f.actions
  end

  index column_chooser: false do
    selectable_column
    id_column
    column :reference
    column :status
  end
end
