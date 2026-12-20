ENV["RAILS_ENV"]="test"
ENV["REDIS_URL"]||="redis://127.0.0.1:6379/8"
require_relative "../config/environment"
abort "Test database only" unless Rails.env.test? && ActiveRecord::Base.connection.current_database.end_with?("_test")
require "rspec/core"
require "rspec/expectations"
require "rspec/mocks"
require "action_dispatch/testing/integration"
RSpec.configure do |config|
  config.around do |example|
    ActiveRecord::Base.transaction do
      example.run
      raise ActiveRecord::Rollback
    end
  end
end
