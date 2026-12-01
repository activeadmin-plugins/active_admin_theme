# A form that wraps its result panels, as a page built with ActiveAdmin's form
# DSL does: the actions, then tabs and a collapsible panel inside the form.
ActiveAdmin.register_page "Form panels" do
  menu false

  content do
    active_admin_form_for :search, url: "#", html: {id: "form-panels"} do |f|
      f.inputs do
        f.input :query, as: :string
      end
      f.actions { f.submit "Run" }
      panel "Result", id: "form-result" do
        tabs do
          tab("Matches") { para "Matches" }
          tab("Candidates") { para "Candidates" }
        end
      end
      panel "JSON", id: "form-json", collapsible: true do
        pre "{}"
      end
    end
  end
end
