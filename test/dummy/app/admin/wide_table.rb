# Demo page with a table wider than the viewport, so the page scrolls
# horizontally — used to show the header + title bar (title on the left, the
# action button on the right) staying pinned while the table scrolls under them.
ActiveAdmin.register_page "Wide table" do
  menu parent: "Demo pages", priority: 4

  # Several action items, to check how the title bar lays them out.
  action_item(:edit_record) { link_to "Edit record", "#" }
  action_item(:export_csv) { link_to "Export CSV", "#" }
  action_item(:new_record) { link_to "New record", "#" }

  content do
    # Locals, not constants: assignment inside this block is lexically
    # top-level (it lands on Object), and AA re-loads every app/admin file on
    # dev reload, re-assigning the constant with a warning each time.
    cols = (1..12).map { |i| "Column #{i}" }
    # Enough rows that the page also scrolls vertically, so the sticky thead
    # (opted in below) actually sticks and the test can observe it.
    rows = (1..40).map { |r| (1..12).map { |c| "row #{r} / value #{c}" } }

    # nowrap + a min cell width so the 12 columns push the table past the
    # viewport and the page scrolls sideways (what the sticky bars are for).
    text_node <<~HTML.html_safe
      <style>#wrapper .wide-demo td, #wrapper .wide-demo th {
        white-space: nowrap; min-width: 150px;
      }</style>
    HTML
    panel "A table wider than the viewport" do
      head = "<thead><tr>" + cols.map { |c| "<th>#{ERB::Util.html_escape(c)}</th>" }.join + "</tr></thead>"
      body = rows.map do |row|
        "<tr>" + row.map { |cell| "<td>#{ERB::Util.html_escape(cell)}</td>" }.join + "</tr>"
      end.join
      text_node(
        # with-sticky-headers does nothing in a panel: the header scrolls away
        # (test/layout_test.rb).
        (%(<table class="index_table with-sticky-headers wide-demo">) + head + "<tbody>" + body + "</tbody></table>")
          .html_safe
      )
    end

    panel "A table_for with with-sticky-headers, which a panel ignores" do
      table_for (1..30).to_a, class: "with-sticky-headers", id: "sticky-table-for" do
        column("Row") { |n| "Row #{n}" }
        column("Value") { |n| "Value #{n}" }
      end
    end
  end
end
