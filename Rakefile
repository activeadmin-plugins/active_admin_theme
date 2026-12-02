require "bundler/gem_tasks"

desc "Build the dummy app's Tailwind CSS (npm CLI)"
task :assets do
  Dir.chdir("test/dummy") do
    unless Dir.exist?("node_modules")
      sh "npm #{ENV['CI'] ? 'ci' : 'install'} --no-audit --no-fund"
    end
    sh "npm run build"
  end
end

desc "Smoke test: every demo page renders with the theme (builds CSS first)"
task test: :assets do
  Dir["test/*_test.rb"].sort.each { |file| ruby file }
end

desc "Regenerate the README screenshots under img/ (builds CSS first, needs Chrome)"
task screenshots: :assets do
  ruby "test/readme_screenshots.rb"
end

task default: :test
