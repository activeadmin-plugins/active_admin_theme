# Date and datetime inputs that active_admin_theme/date_input shows as ISO text.
# The form sends a GET back here, and the page prints the params it got.
ActiveAdmin.register_page "Date inputs" do
  menu parent: "Demo pages"

  content do
    sent = params.fetch(:event, {}).permit!.to_h
    active_admin_form_for :event, url: admin_date_inputs_path, method: :get, html: {id: "date-inputs"} do |f|
      f.inputs do
        f.input :starts_on, as: :date_picker, input_html: {value: sent["starts_on"] || "2026-09-12"}
        f.input :ends_on, as: :date_picker, input_html: {value: sent["ends_on"], min: "2026-01-01", max: "2026-12-31"}, hint: "2026 only"
        f.input :starts_at, as: :datetime_picker, input_html: {value: sent["starts_at"] || "2026-09-12T10:30"}
        f.input :native_on, as: :date_picker, input_html: {value: sent["native_on"], data: {aat_native_date: true}}, hint: "data-aat-native-date keeps the native input"
      end
      f.actions { f.submit "Send" }
    end
    panel "Sent params", id: "date-inputs-sent" do
      pre sent.empty? ? "nothing sent" : JSON.pretty_generate(sent)
    end
  end
end
