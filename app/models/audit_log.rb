class AuditLog < ActiveRecord::Base
  belongs_to :actor, class_name:"User"
  def self.record(user,c,action,resource=nil,details={})
    org = user.organization
    # Serialize chain appends while allowing concurrent foreign-key references.
    org.with_lock("FOR NO KEY UPDATE") do
      prev = where(organization_id:org.id).order(:id).last&.sha256
      row = new(organization_id:org.id,case_id:c&.id,actor:user,action:,resource:resource.to_s,details:,previous:prev,created_at:Time.current,**(Current.client||{}))
      row.sha256 = row.fingerprint
      row.save!
      row
    end
  end
  def fingerprint
    Integrity.hash(attributes.except("id","sha256","updated_at").merge("created_at"=>created_at.utc.iso8601(6)))
  end
end
