module SessionActions
  private
  def session_request
    if !@post
      return {user:@me&.public_data,demo:CryptoForensics::DEMO,start:session[:demo_start],roles:User::ROLES,mfa_required:Authenticator.required?}
    end
    email=@body["email"].to_s.strip.downcase
    case @parts[1]
    when "enroll","confirm","disable"
      deny unless @me
      deny("Authenticator settings are unavailable for shared demo users.") if CryptoForensics::DEMO && @me.email.end_with?("@demo.test")
      case @parts[1]
      when "enroll"
        deny("Check your password.") unless @me.authenticate(@body["password"].to_s)
        raise ArgumentError,"Account already enrolled" if @me.authenticator.present?
        secret=ROTP::Base32.random
        session[:enrollment]={"key"=>secret,"expires"=>5.minutes.from_now.to_i,"account"=>@me.id}
        return {secret:}
      when "confirm"
        pending=session[:enrollment]
        raise ArgumentError,"Start enrollment again" unless pending && pending["expires"]>Time.current.to_i && pending["account"]==@me.id
        Authenticator.enable(@me,pending["key"],@body["otp"])
        session.delete(:enrollment)
      when "disable"
        deny if Authenticator.required?
        @me.with_lock("FOR NO KEY UPDATE") do
          deny("Check your password.") unless @me.authenticate(@body["password"].to_s) && @me.authenticator.present?
          Authenticator.verify!(@me,@body["otp"])
          @me.update!(authenticator:nil,last_otp_at:nil,epoch:@me.epoch+1)
          AuditLog.record(@me,nil,"Authenticator disabled",@me.id)
        end
      end
      session[:epoch]=@me.epoch
      return @me.public_data
    when "logout"
      if @me
        @me.increment!(:epoch) unless CryptoForensics::DEMO && @me.email.end_with?("@demo.test")
        AuditLog.record(@me,nil,"Signed out")
      end
      reset_session
      session[:demo_start]=false
      return {}
    when "demo"
      deny unless CryptoForensics::DEMO
      role=@body["role"]||"Administrator"
      account=User.find_by!(email:"#{role.downcase}@demo.test",active:true)
    when "login"
      account=User.find_by(email:,active:true)
      deny("Incorrect email or password.",401) unless account&.authenticate(@body["password"].to_s)
    when "forgot"
      account=User.find_by(email:,active:true)
      res={message:"If that account is active, a reset link has been issued."}
      if account
        token=issue_token(account.organization,email,account.role,"reset")
        path="/reset-password/#{token}"
        if CryptoForensics::DEMO && email.end_with?("@demo.test")
          res[:path]=path
        elsif ENV["SMTP_HOST"].present?
          require "net/smtp"
          mail=Net::SMTP.new(ENV["SMTP_HOST"],ENV.fetch("SMTP_PORT",587).to_i)
          mail.enable_starttls
          mail.start("localhost",ENV["SMTP_USER"],ENV["SMTP_PASSWORD"],:plain){|m|m.send_message("Subject: Reset your CryptoForensics password\r\n\r\n#{ENV.fetch('APP_URL')}#{path}",ENV.fetch("SMTP_FROM"),email)}
        end
      end
      return res
    when "reset","invite"
      inv=Invitation.find_by!(digest:Integrity.hash(required("token")),kind:@parts[1],accepted_at:nil)
      inv.with_lock do
        raise ArgumentError,"Link expired or already used" if inv.accepted_at || inv.expires_at<Time.current
        if inv.kind=="reset"
          account=User.find_by!(organization_id:inv.organization_id,email:inv.email,active:true)
          Authenticator.verify!(account,@body["otp"])
          account.update!(password:required("password",72),epoch:account.epoch+1)
        else
          account=User.create!(name:required("name",80),organization_id:inv.organization_id,email:inv.email,role:inv.role,password:required("password",72))
        end
        inv.update!(accepted_at:Time.current)
        Invitation.where(kind:inv.kind,organization_id:inv.organization_id,email:inv.email,accepted_at:nil).update_all(accepted_at:Time.current)
      end
    else raise ActiveRecord::RecordNotFound
    end
    Authenticator.verify!(account,@body["otp"]) if %w[demo login].include?(@parts[1])
    reset_session
    session[:uid]=account.id
    session[:epoch]=account.epoch
    session[:demo_start]=false
    duration=@body["remember"] ? 14.days : 10.hours
    session[:until]=duration.from_now.to_i
    request.session_options[:expire_after]=duration.to_i
    account.update!(last_login_at:Time.current)
    AuditLog.record(account,nil,"Signed in",account.id)
    account.public_data
  end
  def issue_token(org,email,role,kind)
    token=SecureRandom.urlsafe_base64(32)
    Invitation.create!(organization_id:org.id,email:,role:,kind:,digest:Integrity.hash(token),expires_at:(kind=="reset" ? 30.minutes : 2.days).from_now)
    token
  end
end
