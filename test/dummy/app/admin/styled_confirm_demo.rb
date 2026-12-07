# Every kind of element that rails-ujs confirms (test/styled_confirm_test.rb).
# They send to the echo action, which prints the verb and the parameters.
ActiveAdmin.register_page "Styled confirm" do
  menu false

  page_action :echo, method: [:get, :delete] do
    submitted = params.to_unsafe_h.except("authenticity_token", "_method", "controller", "action")
    render plain: "#{request.request_method} #{submitted.to_json}"
  end

  page_action :echo_other do
    render plain: "other #{params.to_unsafe_h.slice("note", "kind", "commit").to_json}"
  end

  content do
    echo = "/admin/styled_confirm/echo"
    panel "Links" do
      para { link_to "Open it", "#{echo}?to=link", data: {confirm: "Open it?\nIt has two lines."} }
      para { link_to "Delete it", echo, method: :delete, data: {confirm: "Delete it?"} }
      para { link_to "New tab", "#{echo}?to=tab", target: "_blank", data: {confirm: "Open a tab?"} }
      para { text_node '<button type="button" onclick="this.textContent = window.confirm(\'Own?\')">Own confirm</button>'.html_safe }
    end
    panel "Forms" do
      text_node <<~HTML.html_safe
        <form id="confirm-form" action="#{echo}" method="get" data-confirm="Send the form?">
          <input name="note" value="hi"><button type="submit" name="kind" value="first">First</button> <button type="submit" name="kind" value="second">Second</button>
          <button type="submit" name="kind" value="third" formaction="#{echo}_other">Third</button>
        </form>
        <form id="confirm-button" action="#{echo}" method="get"><input type="submit" name="commit" value="Save" data-confirm="Save it?" data-disable-with="Saving">
          <input type="submit" name="commit" value="Copy" formaction="#{echo}_other" data-confirm="Copy it?"></form>
        <label><input type="checkbox" id="confirm-change" name="on" data-remote="true" data-type="text" data-url="#{echo}" data-confirm="Switch it?"> Remote switch</label>
        <select id="confirm-select" name="size" data-tom-select="false" data-remote="true" data-type="text" data-url="#{echo}" data-confirm="Resize it?"><option>S</option><option>M</option></select>
      HTML
    end
  end
end
