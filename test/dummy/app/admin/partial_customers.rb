# A resource with its own _form partial, which replaces ActiveAdmin's partial and
# its main-content-container wrapper (test/form_look_test.rb).
ActiveAdmin.register Customer, as: "PartialCustomer" do
  menu false
  permit_params :name, :email, :status
end
