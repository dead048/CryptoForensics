require_relative "boot"
require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "sidekiq"
require "redis"
require "csv"
require "prawn"
require "bcrypt"
require "net/http"
require "digest"
require "securerandom"

module CryptoForensics
  VERSION = "1.2.0"
  DEPLOYED = %w[production staging].include?(Rails.env)
  DEMO = !DEPLOYED && ENV.fetch("DEMO_MODE","true") == "true"
  CACHE = Redis.new(url: ENV.fetch("REDIS_URL","redis://127.0.0.1:6379/0"), timeout: 1)
  class Application < Rails::Application
    config.load_defaults 8.1
    config.eager_load = DEPLOYED
    config.enable_reloading = false
    config.time_zone = "UTC"
    config.active_record.schema_format = :sql if ENV["SQL_DUMP"]
    config.active_record.dump_schema_after_migration = false
    config.filter_parameters += %i[password token email secret cookie address seed body content bytes quote data otp authenticator holder account_ref record_ref payload signature]
    config.log_level = :warn
    config.public_file_server.enabled = true
    config.session_store :cookie_store, key: "_cf", same_site: :lax, secure: DEPLOYED, httponly: true
    config.action_controller.forgery_protection_origin_check = DEPLOYED
    config.force_ssl = DEPLOYED
    config.assume_ssl = DEPLOYED && ENV["BEHIND_TLS_PROXY"] == "true"
    config.hosts.concat(["localhost", "127.0.0.1"]) if Rails.env.test?
    config.hosts << ENV["APP_HOST"] if ENV["APP_HOST"].present?
    config.hosts << ENV["CODEX_PREVIEW_HOST"] if DEMO && ENV["CODEX_PREVIEW_HOST"].present?
    if DEPLOYED
      %w[SECRET_KEY_BASE DATABASE_URL REDIS_URL APP_HOST STORAGE_BUCKET APP_URL].each { |key| raise "#{key} required" if ENV[key].blank? }
      raise "Disable demo" unless ENV["DEMO_MODE"]=="false"
    end
  end
end
