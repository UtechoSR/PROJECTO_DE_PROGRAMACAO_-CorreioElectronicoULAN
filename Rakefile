require 'rake'
require 'rake/testtask'
require_relative 'app/app'
namespace :db do
  task :migrate do
    require 'sequel/extensions/migration'
    Sequel::Migrator.run(DB, 'db/migrations')
    puts 'Migrações concluídas.'
  end
  task :seed do
    Rake::Task['db:migrate'].invoke
    load 'db/seeds.rb'
  end
end
Rake::TestTask.new(:test) { |t| t.libs << 'test'; t.pattern = 'test/**/*_test.rb' }
task default: :test
