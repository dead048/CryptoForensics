module AdminActions
  private
  def admin_request
    name=@parts.first=="admin" ? @parts[1] : @parts.first
    deny unless @me.admin? || (name=="audit-log" && @me.role=="Auditor")
    org=@org
    if name=="audit-log"
      scope=AuditLog.where(organization_id:org.id)
      scope=scope.where(case_id:@me.cases.select(:id)) unless @me.admin?
      if @post
        prev=nil
        ok=scope.order(:id).all? do |row|
          valid=row.fingerprint==row.sha256 && (!@me.admin? || row.previous==prev)
          prev=row.sha256
          valid
        end
        AuditLog.record(@me,nil,"Audit verification",nil,{valid:ok})
        return {valid:ok}
      end
      return Workspace.events(scope.order(id: :desc))
    end
    unless @post
      return User.where(organization_id:org.id).map(&:public_data) if %w[users memberships].include?(name)
      return system_health if name=="system-health"
      return {organization:org,settings:org.settings,labels:EntityLabel.where(organization_id:org.id).order(id: :desc),rules:Analysis::RULES,defaults:Analysis::WEIGHTS,providers:%w[Demo Import Mempool Blockstream]}
    end
    if name=="providers" && @body["check"]
      started=Time.current
      provider=required("check")
      response=case provider
      when "Demo" then DemoProvider.new.health_check
      when "Import" then {available:true,message:"File validator available"}
      when "Core" then BlockchainProviders::BitcoinCoreRpcProvider.new.health_check
      when "Mempool","Blockstream" then BlockchainProviders::PublicProvider.new(provider).health_check
      else raise ArgumentError,"Unknown provider"
      end
      return response.merge(ms:((Time.current-started)*1000).round)
    end
    org.with_lock("FOR NO KEY UPDATE") do
      settings=org.settings.deep_dup
      result={}
      case name
      when "users","memberships"
        role=required("role")
        raise ArgumentError,"Invalid role" unless User::ROLES.include?(role)
        if @body["id"]
          user=User.where(organization_id:org.id).find(@body["id"])
          raise ArgumentError,"Ask another administrator to change your role" if user.id==@me.id
          user.update!(role:,active:@body["active"]==true,epoch:user.epoch+1)
        else
          email=required("email",160).downcase
          raise ArgumentError,"Invalid or registered email" if !email.match?(URI::MailTo::EMAIL_REGEXP) || User.exists?(email:)
          token=issue_token(org,email,role,"invite")
          result={path:"/invite/#{token}"}
        end
      when "organization","organizations"
        org.update!(name:required("name",100),jurisdiction:required("jurisdiction",80),retention:Integer(@body["retention"]).clamp(1,36500))
        settings["evaluation"]=@body["evaluation"]==true
      when "providers"
        settings["providers"]=Array(@body["providers"]) & %w[Demo Import Mempool Blockstream]
      when "labels"
        address=Bitcoin.seed(required("address"))
        raise ArgumentError,"Provide an address" unless Bitcoin.address?(address)
        EntityLabel.create!(organization_id:org.id,address:,source:url!(required("source")),category:required("category",40),label:required("label",120),confidence:required("confidence",30),verified:@body["verified"]==true)
      when "risk-models"
        settings["models"]||={"R1"=>Analysis::WEIGHTS}
        if @body["version"]
          raise ArgumentError,"Unknown model" unless settings["models"].key?(@body["version"])
          settings["model"]=@body["version"]
        else
          v="R#{settings["models"].length+1}"
          settings["models"][v]=Analysis::WEIGHTS.keys.index_with{|k|Integer(@body[k]).clamp(0,50)}
          settings["model"]=v
        end
      when "analysis-rules"
        settings["disabled"]=Array(@body["disabled"]) & Analysis::RULES.keys
      else raise ActiveRecord::RecordNotFound
      end
      org.update!(settings:)
      AuditLog.record(@me,nil,"Administration updated",name,@body.except("email","token","password"))
      result
    end
  end
  def system_health
    require "sidekiq/api"
    redis=CryptoForensics::CACHE.ping=="PONG" rescue false
    runs=AnalysisRun.summaries.where(case_id:@me.cases.select(:id)).order(id: :desc).limit(100)
    {database:ActiveRecord::Base.connection.select_value("SELECT 1")==1,redis:,workers:redis ? Sidekiq::ProcessSet.new.size : 0,queue:redis ? Sidekiq::Queue.new.size : nil,storage:ENV["STORAGE_BUCKET"].present? ? Integrity.bucket.exists? : File.writable?(Rails.root.join("storage")),failures:runs.count{|r|r.status=="Failed"},runs:runs.map(&:summary),version:CryptoForensics::VERSION}
  end
end
