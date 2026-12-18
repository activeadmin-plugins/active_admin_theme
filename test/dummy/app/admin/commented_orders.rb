# Order show pages with ActiveAdmin's comments: none on order 1, two on order 2
# and more than one page on order 3 (config/environment.rb).
ActiveAdmin.register Order, as: "CommentedOrder" do
  menu false
  config.comments = true
  actions :index, :show
end
