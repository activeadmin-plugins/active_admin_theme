# An index that remembers its filters, sort, scope and page size
# (test/index_state_test.rb). /admin/remembered_orders/ping redirects to the
# bare index with a flash message.
ActiveAdmin.register Order, as: "RememberedOrder" do
  menu false
  config.batch_actions = false
  config.per_page = [10, 30]

  filter :status, as: :select, collection: Order::STATUSES
  filter :reference

  scope :all, default: true
  scope(:paid) { |orders| orders.where(status: "paid") }

  collection_action :ping do
    redirect_to collection_path, notice: "Pinged"
  end

  index remember_state: true do
    id_column
    column :reference
    column :status
  end
end
