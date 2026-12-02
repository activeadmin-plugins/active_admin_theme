source 'https://rubygems.org'

# Specify your gem's dependencies in active_admin_theme.gemspec

# Run against an unreleased ActiveAdmin, such as a branch with the layout hooks:
#   ACTIVEADMIN_PATH=../activeadmin bundle exec rake test
#   ACTIVEADMIN_BRANCH=extensible-layout bundle exec rake test
if ENV["ACTIVEADMIN_PATH"]
  gem "activeadmin", path: ENV["ACTIVEADMIN_PATH"]
elsif ENV["ACTIVEADMIN_BRANCH"]
  gem "activeadmin", github: ENV.fetch("ACTIVEADMIN_REPO", "senid231/activeadmin"), branch: ENV["ACTIVEADMIN_BRANCH"]
end
gemspec

# Dummy ActiveAdmin 4 app (test/dummy): importmap + propshaft, Tailwind CSS
# built with the npm CLI. It hosts the Capybara tests and the screenshot
# scripts.
group :development, :test do
  gem 'rake'
  gem 'rails', '~> 8.0'
  gem 'propshaft'
  gem 'importmap-rails'
  gem 'sqlite3'
  gem 'puma'
  gem 'capybara'
  gem 'cuprite'
  gem 'rspec-expectations'
  # Drives the dummy app in the tests of active_admin_theme/page_objects. Not on
  # RubyGems yet, so pinned to a commit.
  gem 'active_admin_page_objects', github: 'activeadmin-plugins/active_admin_page_objects', ref: '06b7f8cf06516aa2ffa511755f4afa2c678a4590'
  # Tests the searchable select with its None and Present filter options. Not on RubyGems, so pinned to its tag.
  gem 'active_admin_filter_extensions', github: 'activeadmin-plugins/active_admin_filter_extensions', tag: 'v1.3.0'
end
