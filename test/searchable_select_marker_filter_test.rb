# Browser test (headless Chrome): a remote searchable select filter with the
# None and Present options of active_admin_filter_extensions, driven through
# the page objects. The filter gem is loaded here only, so the other tests run
# without it.
ENV["RAILS_ENV"] ||= "test"
require_relative "dummy/config/application"
require "active_admin_filter_extensions"
require_relative "page_objects_helper"

class SearchableSelectMarkerFilterTest < PageObjectsTestCase
  class MarkerCityIndex < ActiveAdminPageObjects::Page
    set_url "/admin/marker_cities"
    section :table, ActiveAdminPageObjects::Table
    section :filters, ActiveAdminPageObjects::Filters
  end

  def setup
    super
    @nowhere = City.new(name: "Nowhere")
    @nowhere.save!(validate: false)
  end

  def teardown
    super
    @nowhere.delete
  end

  def index
    MarkerCityIndex.new.tap(&:load)
  end

  def test_the_page_renders_the_marked_options
    country = index.filters.filter(:country)
    assert_equal %w[None Present], country.options.first(2)
    assert_selector "select[name='q[country_id_eq]'] option.filter-extensions-none[data-filter-extensions-option='none']", visible: :all
    assert_selector "select[name='q[country_id_eq]'] option.filter-extensions-present[data-filter-extensions-option='present']", visible: :all
  end

  def test_marked_options_stay_listed_across_remote_replies_and_match_the_text
    country = index.filters.filter(:country)
    country.search("Country 0")
    assert country.has_option?("Country 01")
    assert country.has_no_option?("None")
    country.search("Non")
    assert country.has_option?("None")
    assert country.has_no_option?("Present")
    country.search("pres")
    assert country.has_option?("Present")
    assert_selector "#q_country_id + .ts-wrapper .option.filter-extensions-present[data-filter-extensions-option='present']"
  end

  def test_choosing_none_filters_and_stays_selected_after_the_reload
    page_object = index
    page_object.filters.filter(:country).select_option("None")
    page_object.filters.submit
    assert page_object.table.has_rows?(count: 1)
    assert_text "Nowhere"
    country = page_object.filters.filter(:country)
    assert country.has_item?("None")
    assert_equal "__none__", find("select[name='q[country_id_eq]']", visible: :all).value
  end

  def test_choosing_present_leaves_out_records_without_a_country
    page_object = index
    page_object.filters.filter(:country).select_option("Present")
    page_object.filters.submit
    assert page_object.filters.filter(:country).has_item?("Present")
    assert_no_text "Nowhere"
    assert page_object.table.has_rows?
  end
end
