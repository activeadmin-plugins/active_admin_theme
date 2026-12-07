# Every kind of form section: titled, untitled, nested, `for:`, has_many, and
# in a tab and a panel, with Formtastic's own cancel action (test/form_look_test.rb).
ActiveAdmin.register_page "Form sections" do
  menu false

  content do
    shipment = Shipment.new(parcels: [Parcel.new])
    active_admin_form_for shipment, url: "#", html: {id: "form-sections"} do |f|
      f.inputs "Titled section", id: "titled" do
        f.input :reference, hint: "A hint under the field"
        f.inputs "Nested section", id: "nested" do
          f.input :product_sku
        end
      end
      f.inputs id: "untitled" do
        f.input :tag, as: :string
      end
      f.inputs "Section with for:", for: [:country, Country.new], id: "with-for" do |country|
        country.input :name
      end
      f.has_many :parcels do |parcel|
        parcel.input :kind, as: :select, collection: Parcel::KINDS
      end
      tabs do
        tab("Details") do
          f.inputs "In a tab", id: "in-tab" do
            f.input :size, as: :string
          end
        end
      end
      panel "Panel" do
        f.inputs id: "in-panel" do
          f.input :priority, as: :string
        end
      end
      f.inputs(id: "empty") {}
      f.actions do
        f.action :submit
        f.action :cancel, label: "Formtastic cancel"
        f.cancel_link
      end
    end
  end
end
