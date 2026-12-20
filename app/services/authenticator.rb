require "rotp"
class Authenticator
  def self.required? = CryptoForensics::DEPLOYED || ENV["REQUIRE_MFA"]=="true"
  def self.cipher
    key=Rails.application.key_generator.generate_key("cf/totp/v1",32)
    ActiveSupport::MessageEncryptor.new(key,cipher:"aes-256-gcm")
  end

  def self.enable(user,secret,otp)
    user.with_lock("FOR NO KEY UPDATE") do
      raise ArgumentError,"Account already enrolled" if user.authenticator.present?
      time=ROTP::TOTP.new(secret).verify(otp.to_s,drift_behind:30)
      raise ArgumentError,"Check the code and your device time." unless time
      user.update!(authenticator:cipher.encrypt_and_sign(secret,purpose:"user-#{user.id}"),last_otp_at:time,epoch:user.epoch+1)
      AuditLog.record(user,nil,"Authenticator enabled",user.id)
    end
  end

  def self.verify!(user,otp)
    user.with_lock("FOR NO KEY UPDATE") do
      return if user.authenticator.blank?
      secret=cipher.decrypt_and_verify(user.authenticator,purpose:"user-#{user.id}")
      time=ROTP::TOTP.new(secret).verify(otp.to_s,after:user.last_otp_at,drift_behind:30)
      raise ArgumentError,"Enter a fresh six-digit authenticator code." unless time
      user.update!(last_otp_at:time)
    end
  end
end
