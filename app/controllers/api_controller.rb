class ApiController < ApplicationController
  include CaseActions
  include AdminActions
  include SessionActions

  protect_from_forgery with: :exception
  rescue_from ActionController::InvalidAuthenticityToken do
    fail_request("Session check failed. Refresh the page.",403)
  end

  def dispatch_request
    Current.client = {ip:request.remote_ip,agent:request.user_agent.to_s.first(160)}
    @body = request.request_parameters.except("api").deep_stringify_keys
    @parts = params[:path].split("/")
    @post = request.post?
    @me = User.find_by(id:session[:uid],epoch:session[:epoch],active:true) if session[:uid] && session[:until].to_i>Time.now.to_i

    data = catch(:finished) do
      rate_limit!
      next session_request if @parts.first=="session"
      deny("Please sign in",401) unless @me
      deny("Set up your authenticator before opening the workspace.") if Authenticator.required? && @me.authenticator.blank?
      @org = @me.organization
      case @parts.first
      when "workspace"
        Workspace.home(@me)
      when "cases"
        case_request
      when "admin","users","organizations","providers","audit-log","memberships"
        admin_request
      when "evaluation"
        deny unless @me.admin? || @org.settings["evaluation"] && @me.role!="Auditor"
        experiments=Experiment.where(organization_id:@org.id)
        if @post
          Evaluation.run(@me,@body)
        elsif @parts[1]
          experiments.find(@parts[1])
        else
          experiments.order(id: :desc).limit(100).map{|e|e.as_json(except: :dataset).merge("result"=>e.result.except("missed_pairs","unexpected_pairs","unused","unexpected_change","missed_change","missing_transactions"))}
        end
      else raise ActiveRecord::RecordNotFound
      end
    end
    return if performed?
    if data.is_a?(Array) && !@post
      data=data.select{|x|x.to_json.downcase.include?(params[:q].to_s.downcase)} if params[:q].present?
      data=data.sort_by{|x|x.as_json[params[:sort]].to_s} if params[:sort].present?
      data.reverse! if params[:order]=="desc"
      @total=data.length
      per=(params[:per_page]||100).to_i.clamp(1,500)
      data=data.slice(([1,params[:page].to_i].max-1)*per,per)||[]
    end
    render json:{data:,meta:{request_id:request.request_id,total:@total,csrf:form_authenticity_token},errors:[]}
  rescue ActiveRecord::RecordNotFound
    fail_request("Record not found or outside your access.",404)
  rescue ActiveRecord::RecordNotUnique
    fail_request("A matching record already exists.",409)
  rescue ActiveRecord::RecordInvalid => e
    fail_request(e.record.errors.full_messages.join(". "),422)
  rescue ArgumentError,KeyError,TypeError,BlockchainProviders::Failure,Date::Error => e
    fail_request(e.is_a?(ArgumentError) || e.is_a?(BlockchainProviders::Failure) ? e.message.first(220) : "Check required fields and formats.",422)
  rescue StandardError => e
    Rails.logger.error({event:"request_failure",request_id:request.request_id,type:e.class.name,where:e.backtrace.first}.to_json)
    warn e.full_message if Rails.env.development?
    fail_request("Request could not be completed. Retry or check system health.",500)
  end

  private
  def fail_request(message,code)
    render json:{data:nil,errors:[{message:}],meta:{request_id:request.request_id}},status:code
  end
  def deny(message="Your role does not allow this action.",code=403)
    Rails.logger.warn({event:"authorization_denied",user:@me&.id,request_id:request.request_id}.to_json)
    fail_request(message,code)
    throw :finished
  end
  def rate_limit!
    cache=CryptoForensics::CACHE
    if @post && @me && @parts.first=="cases" && @parts[2]=="accounts" && @parts[4]=="disclose"
      guard="account-view:#{@me.id}:#{Time.now.to_i/60}"
      attempts=cache.incr(guard)
      cache.expire(guard,75) if attempts==1
      fail_request("Too many account views. Wait a minute.",429) if attempts>5
    end
    auth=@parts.first=="session" && @post
    key="rate:#{request.remote_ip}:#{Time.now.to_i/60}:#{auth}"
    n=cache.incr(key)
    cache.expire(key,70) if n==1
    if n>(auth ? 30 : 600) || request.content_length>3.megabytes
      fail_request("Request limit reached. Retry in one minute.",429)
      throw :finished
    end
  rescue Redis::BaseError
    raise ArgumentError,"Read-only mode. Queue unavailable." if @post
  end
  def url!(s)
    uri=URI.parse(s.to_s)
    raise ArgumentError,"Use a valid public HTTP(S) reference" unless uri.is_a?(URI::HTTP) && uri.host.present? && !uri.userinfo && s.size<=2048
    s
  rescue URI::Error
    raise ArgumentError,"Invalid URL"
  end
  def required(key,max=4000)
    v=@body[key].to_s.strip
    raise ArgumentError,"Check #{key.humanize} (required, max #{max})" unless v.length.between?(1,max)
    v
  end
end
