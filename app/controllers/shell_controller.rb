class ShellController < ApplicationController
  def index
    session[:demo_start] = true if CryptoForensics::DEMO && request.path == "/" && !session.key?(:demo_start)
  end
  def health
    render json: {version: CryptoForensics::VERSION, status: "ok"}
  end
  def ready
    ActiveRecord::Base.connection.select_value("SELECT 1")
    CryptoForensics::CACHE.ping
    render json: {status: "ready"}
  rescue StandardError
    render json: {status:"unavailable"}, status: 503
  end
end
