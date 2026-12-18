# Every kind of form section: titled, untitled, nested, `for:`, has_many, and
# in a tab and a panel, with Formtastic's own cancel action (test/form_look_test.rb).
ActiveAdmin.register_page "Form sections" do
  menu false

  content do
    shipment = Shipment.new(parcels: [Parcel.new])
    shipment.errors.add(:carrier, "can't be blank")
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
      f.inputs "Hints", id: "hints" do
        f.input :reference, hint: "Text", input_html: {id: "hint_text"}
        f.input :size, as: :select, collection: Shipment::SIZES, tom_select: false, hint: "Select", input_html: {id: "hint_select"}
        f.input :priority, as: :select, collection: Shipment::PRIORITIES, hint: "Searchable select", input_html: {id: "hint_searchable"}
        f.input :tag, as: :text, hint: "Textarea", input_html: {id: "hint_textarea", rows: 2}
        f.input :insured, hint: "Checkbox", input_html: {id: "hint_checkbox"}
        f.input :carrier, as: :string, hint: "Text with an error", input_html: {id: "hint_error"}
        f.input :product_sku, input_html: {id: "hint_none"}
      end
      # Fields with their own class, which a test gives a max-width.
      f.inputs "Own width", id: "own-width" do
        f.input :reference, input_html: {id: "own_text", class: "own-width"}
        f.input :priority, as: :select, collection: Shipment::PRIORITIES, input_html: {id: "own_select", class: "own-width"}
        f.input :tag, as: :date_picker, input_html: {id: "own_date", class: "own-width"}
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
