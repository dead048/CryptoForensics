class User < ActiveRecord::Base
  belongs_to :organization
  has_secure_password
  ROLES = %w[Administrator Lead Analyst Reviewer Auditor]
  validates :role, inclusion:{in:ROLES}
  validates :email, format:{with: URI::MailTo::EMAIL_REGEXP}
  validates :password, length:{minimum:12,maximum:72}, allow_nil:true

  def public_data
    slice(:id,:name,:role,:active,:email,:last_login_at).merge("mfa"=>authenticator.present?,"enrollment_required"=>Authenticator.required? && authenticator.blank?)
  end
  def admin? = role == "Administrator"
  def lead? = admin? || role == "Lead"
  def review? = lead? || role == "Reviewer"
  def cases
    scope = Dossier.where(organization_id:)
    return scope.where(status:%w[Locked Archived]) if role=="Auditor"
    return scope.where(id:CaseMembership.where(user_id:id).select(:case_id)).or(scope.where(owner_id:id)) if role=="Analyst"
    scope
  end
  def permits?(c, ability)
    return false unless active && organization_id==c.organization_id && cases.exists?(id:c.id)
    case ability
    when :read then true
    when :manage then lead?
    when :edit then c.active? && (lead? || role=="Analyst")
    when :review then c.active? && (review? || role=="Analyst")
    when :approve then c.active? && review?
    when :export then role!="Analyst" || c.active?
    end
  end
end
