# Demo of the searchable select: the options endpoints, a form and a filter
# list that use them, paging (71 countries), and a dependent select (city
# follows country). The cities list filters by several countries. The
# dependent lab page shows several parents, an optional parent, a fill that
# selects its only option, a chain behind such a fill, and an endpoint that
# answers with a bare array, and a select whose static options carry classes.
ActiveAdmin.register Customer do
  searchable_select_options label: :name, search: :name_cont, order: :name, per_page: 10
end

ActiveAdmin.register Country do
  menu false
  filter :name
  searchable_select_options order: :name, per_page: 20
end

ActiveAdmin.register City do
  menu false
  filter :name
  filter :country, as: :searchable_select, min_chars: 0, multiple: true
  searchable_select_options order: :name, per_page: 20
  # One city a country, so a dependent select fills with a single option.
  searchable_select_options :capitals, scope: -> { City.where(id: City.group(:country_id).select("MIN(cities.id)")) }, order: :name
  # No order: of its own, so the scope's order counts.
  searchable_select_options :by_country, scope: -> { City.order(country_id: :desc) }, per_page: 4
  # Five cities whose results carry attrs for their <option>.
  searchable_select_options :with_attrs, scope: -> { City.where(id: City.order(:id).limit(5).select(:id)) }, order: :id,
                                         additional_payload: ->(city) { {attrs: {"data-code" => "C#{city.id}", "data-payload" => {country_id: city.country_id}}} }
end

# Searches the country filter inside an OR grouping, as a filter plugin's
# "None" option does, so the search object no longer reports the values.
ActiveAdmin.register City, as: "GroupedCity" do
  menu false
  filter :country, as: :searchable_select, min_chars: 0, multiple: true

  controller do
    def apply_filtering(chain)
      q = params.fetch(:q, {}).permit(country_id_in: []).to_h
      ids = q.delete("country_id_in")
      q["g"] = [{"m" => "or", "country_id_in" => ids, "country_id_null" => "1"}] if ids.present?
      @search = chain.ransack(q)
      @search.result
    end
  end
end

ActiveAdmin.register NetworkCode do
  menu false
  searchable_select_options value: :mnc, label: :name
  searchable_select_options :by_key, value: :code, label: :name, id_search: true
end

ActiveAdmin.register Order do
  menu parent: "Demo pages", priority: 6
  permit_params :reference, :status, :customer_id, :country_id, :city_id

  filter :customer, as: :searchable_select, min_chars: 0
  filter :country, as: :searchable_select, min_chars: 0
  filter :city, as: :searchable_select, min_chars: 0, depends_on: :country_id_eq, depends_placeholder: "Select a country first"
  filter :status, as: :select, collection: Order::STATUSES

  index do
    selectable_column
    id_column
    column :reference
    column :customer
    column :country
    column :city
    column :status
    actions
  end

  form do |f|
    f.inputs do
      f.input :reference
      f.input :customer, as: :searchable_select, min_chars: 0, placeholder: "Search customers"
      f.input :country, as: :searchable_select, min_chars: 0
      f.input :city, as: :searchable_select, min_chars: 0, depends_on: :country_id, depends_placeholder: "Select a country first"
      f.input :status, as: :select, collection: Order::STATUSES
    end
    f.actions
  end
end

ActiveAdmin.register_page "Dependent lab" do
  menu parent: "Demo pages", priority: 9

  # The shorter reply: a bare array whose items name the id `value`.
  page_action :bare_customers, method: :get do
    customers = Customer.where("name LIKE ?", "%#{params[:term]}%").order(:name).limit(5)
    render json: customers.map { |customer| {value: customer.id, text: customer.name} }
  end

  # Labels that the search does not match whole: the name and the id.
  page_action :coded_customers, method: :get do
    customers = Customer.where("name LIKE ?", "%#{params[:term]}%").order(:name).limit(5)
    render json: customers.map { |customer| {value: customer.id, text: "#{customer.name} (##{customer.id})"} }
  end

  content do
    # test/page_objects_searchable_select_test.rb
    panel "Listed on open" do
      active_admin_form_for Order.new, as: :listed, url: "#", html: {id: "lab-listed"} do |f|
        f.inputs do
          f.input :customer, as: :searchable_select, url: "/admin/dependent_lab/coded_customers", min_chars: 0
        end
      end
      # No min_chars: of its own, so it follows ActiveAdminTheme.searchable_select_min_chars.
      active_admin_form_for Order.new, as: :inherited, url: "#", html: {id: "lab-inherited"} do |f|
        f.inputs do
          f.input :customer, as: :searchable_select, url: "/admin/dependent_lab/coded_customers"
        end
      end
      div id: "lab-plain-kind" do
        text_node helpers.select_tag("plain_kind", helpers.options_for_select(%w[fraud other]), include_blank: true,
                                     data: {placeholder: "Any kind", tom_select: {search: false}})
      end
    end

    panel "Several parents" do
      active_admin_form_for Shipment.new, url: "#", html: {id: "lab-several"} do |f|
        f.inputs do
          f.input :country, as: :searchable_select, min_chars: 0, multiple: true
          f.input :insured
          f.input :city, as: :searchable_select, depends_on: %i[country_id insured], depends_param: {country_id: "q[country_id_in]", insured: "insured"},
                         depends_placeholder: "Pick countries first", load_all: true
          f.input :street, as: :searchable_select, depends_on: :city_id, depends_optional: true, load_all: true
        end
      end
    end

    panel "Auto select and a bare reply" do
      active_admin_form_for Order.new, url: "#", html: {id: "lab-auto"} do |f|
        f.inputs do
          f.input :country, as: :searchable_select, min_chars: 0
          f.input :city, as: :searchable_select, options_name: :capitals, depends_on: :country_id, load_all: true, auto_select_single: true
          f.input :customer, as: :searchable_select, url: "/admin/dependent_lab/bare_customers", min_chars: 0
        end
      end
    end

    # depends_keep_value, depends_empty_param, result attrs and the tom_select switches
    # (test/searchable_select_switches_test.rb).
    panel "Switches" do
      active_admin_form_for Shipment.new, as: :keep, url: "#", html: {id: "lab-keep"} do |f|
        f.inputs do
          f.input :insured
          f.input :city, as: :searchable_select, options_name: :with_attrs, depends_on: :insured, depends_param: "insured",
                         load_all: true, depends_keep_value: true
        end
      end
      active_admin_form_for Shipment.new, as: :empty, url: "#", html: {id: "lab-empty"} do |f|
        f.inputs do
          f.input :country, as: :searchable_select, min_chars: 0
          f.input :city, as: :searchable_select, depends_on: :country_id, depends_empty_param: "q[country_id_null]", load_all: true
        end
      end
      # The server lists the selected codecs first, in their saved order.
      codecs = helpers.options_for_select([["Opus", 3], ["G711", 1], ["G729", 2], ["AMR", 4]], [3, 1])
      text_node helpers.select_tag("codec_ids", codecs, multiple: true, id: "lab-sortable", data: {tom_select: {sortable: true}})
      kinds = helpers.options_for_select([["Fraud", "fraud"], ["Other", "other"]], "other")
      text_node helpers.select_tag("kind", kinds, include_blank: true, id: "lab-no-clear", data: {tom_select: {clear: false, search: false}})
    end

    # load_all selects that the page opens disabled, and a short select that takes new values.
    panel "Disabled, and create" do
      shipment = Shipment.new(country: Country.order(:id).first)
      active_admin_form_for shipment, as: :held, url: "#", html: {id: "lab-held"} do |f|
        f.inputs do
          f.input :country, as: :searchable_select, min_chars: 0
          f.input :city, as: :searchable_select, depends_on: :country_id, load_all: true, input_html: {disabled: true}
          f.input :street, as: :searchable_select, load_all: true, url: "/admin/cities/with_attrs_options", input_html: {disabled: true}
        end
      end
      text_node helpers.select_tag("tags", helpers.options_for_select(%w[gift bulk]), multiple: true, id: "lab-create", data: {tom_select: {create: true}})
      text_node helpers.select_tag("tag", helpers.options_for_select(%w[gift bulk]), include_blank: true, id: "lab-create-one", data: {tom_select: {create: true}})
      text_node helpers.select_tag("held_kind", helpers.options_for_select(%w[fraud other], "other"), include_blank: true, disabled: true, id: "lab-disabled-one", data: {tom_select: {search: false}})
      text_node helpers.select_tag("held_tags", helpers.options_for_select(%w[gift bulk], %w[gift bulk]), multiple: true, disabled: true, id: "lab-disabled-many", data: {tom_select: {search: false}})
      text_node helpers.select_tag("plain", helpers.options_for_select(%w[gift bulk]), multiple: true, id: "lab-multiple", data: {tom_select: true})
    end

    # Options as active_admin_filter_extensions renders its None and Present choices.
    panel "Option classes" do
      choices = [
        ["Alpha", "alpha"],
        ["None", "__none__", {class: "filter-extensions-option filter-extensions-none custom-x", data: {filter_extensions_option: "none"}}],
        ["Present", "__present__", {class: "filter-extensions-option filter-extensions-present", data: {filter_extensions_option: "present"}}]
      ]
      text_node helpers.select_tag("option_classes", helpers.options_for_select(choices), include_blank: true, id: "lab-option-classes", data: {tom_select: true})
    end

    # The city picks itself while it loads, and the street waits for it.
    panel "A chain with an auto select" do
      active_admin_form_for Shipment.new, as: :route, url: "#", html: {id: "lab-chain"} do |f|
        f.inputs do
          f.input :country, as: :searchable_select, min_chars: 0
          f.input :city, as: :searchable_select, options_name: :capitals, depends_on: :country_id, load_all: true, auto_select_single: true
          f.input :street, as: :searchable_select, depends_on: :city_id, load_all: true
        end
      end
    end
  end
end

# A remote searchable select filter with the None and Present options of
# active_admin_filter_extensions; only the browser test that loads the gem
# registers it.
if defined?(ActiveAdminFilterExtensions)
  ActiveAdmin.register City, as: "MarkerCity" do
    config.sort_order = "name_asc"
    filter :country, as: :searchable_select, extensions: {none: true, present: true}
    filter :name
  end
end
