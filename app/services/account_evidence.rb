# A custodian can attest to one credited account for one confirmed output.
# No statement is propagated to other outputs, senders, clusters or risk scores.
class AccountEvidence
  PURPOSES=["Independent case review","Resolve contradictory records","Legal review"].freeze
  BASES={"Supported"=>["Issuer record corroborated","Independent case evidence corroborates"],
         "Disputed"=>["Source requires clarification","Contradictory evidence"],
         "Excluded"=>["Custodian correction","Outside scope","Source cannot be relied on"]}.freeze
  attr_reader :c,:source
  def initialize(c)
    @c=c
    @source=CustodianReceipt.new(c)
  end

  def records
    @records||=AccountLink.where(case_id:c.id).includes(:reviews,:evidence_item).order(id: :desc).to_a
  end

  def latest(r) = r.reviews.to_a.last&.decision

  def status(row)
    return "Excluded" if latest(row)=="Excluded"
    return "Expired" if row.expires_at<=Time.current
    return "Source unavailable" unless source.current?(row)
    competitors=records.select{|r|r.txid==row.txid && r.vout==row.vout && latest(r)!="Excluded" && r.expires_at>Time.current}
    return "Competing records" if competitors.length>1
    # A newly raised conflict must be reviewed again, even after its resolution.
    if latest(row)=="Supported"
      last=row.reviews.to_a.last.created_at
      return "Review again" if records.any?{|r|r.txid==row.txid && r.vout==row.vout && r.id!=row.id && r.created_at>last}
    end
    latest(row)||"Awaiting review"
  end

  def summary(row)
    row.as_json.merge("status"=>status(row),"history"=>row.reviews.as_json,"evidence_hash"=>row.evidence_item.sha256)
  end

  def panel
    {mode:source.mode,records:records.map{|row|summary(row)},purposes:PURPOSES,bases:BASES}
  end

  def snapshot
    records.map do |row|
      source.read(row) if status(row)=="Supported"
      summary(row)
    end
  end

  def import(user,body)
    training=source.mode=="Training"
    if training
      raise ArgumentError,"Only fictional records are permitted." unless body["simulate"]==true && !body.key?("content")
      data,issuer,digest=source.simulated(body["txid"],body["vout"])
      stored=data.to_json
    else
      data,issuer,digest=source.verify(body["content"])
      stored=source.seal(body.fetch("content"),digest)
    end
    raise ArgumentError,"Record already collected." if records.any?{|row|row.digest==digest}
    raise ArgumentError,"Case limit of 100 account records reached." if records.size>=100
    pay=data.fetch("payment")
    file=Integrity.capture(c,user,training ? "fictional-account.json" : "account-receipt.enc",issuer[:name],
      "Custodian receipt",stored,{training:,digest:,txid:pay["txid"],vout:pay["vout"]})
    row=AccountLink.create!(case_id:c.id,user_id:user.id,evidence_item:file,training:,digest:,issuer:data["issuer"],
      institution:issuer[:name],fingerprint:issuer[:fingerprint],txid:pay["txid"],vout:pay["vout"],
      address:pay["address"],sats:pay["sats"],issued_at:Time.at(data["issued_at"]),expires_at:Time.at(data["expires_at"]))
    @records=nil
    AuditLog.record(user,c,"Account record collected",row.id,{evidence:file.id,training:,digest:})
    summary(row)
  end

  def perform(user,body,item,action)
    raise ArgumentError,"The case is read only." unless c.active?
    if !item
      return import(user,body)
    elsif item=="request"
      raise ArgumentError,"Configure a trusted issuer in a private deployment." unless source.mode=="Signed"
      pay=source.payment(body["txid"],body["vout"])
      AuditLog.record(user,c,"Payment reference prepared",pay["txid"],{vout:pay["vout"]})
      return pay
    end
    row=records.find{|r|r.id.to_s==item.to_s}
    raise ActiveRecord::RecordNotFound unless row
    case action
    when "disclose"
      purpose=body["purpose"]
      raise ArgumentError,"Choose a review purpose." unless PURPOSES.include?(purpose)
      unless row.training
        raise ArgumentError,"Enable your authenticator first." if user.authenticator.blank?
        Authenticator.verify!(user,body["otp"])
      end
      details=source.read(row)
      AuditLog.record(user,c,"Restricted account viewed",row.id,{purpose:,training:row.training})
      details
    when "review"
      raise ArgumentError,"A different reviewer is required." if row.user_id==user.id
      decision=body["decision"]
      basis=body["basis"]
      raise ArgumentError,"Choose a review basis." unless BASES.fetch(decision,[]).include?(basis)
      if decision=="Supported"
        raise ArgumentError,"Resolve competing records or check validity first." unless ["Awaiting review","Disputed","Review again"].include?(status(row))
        inspected=c.events.where(actor_id:user.id,action:"Restricted account viewed",resource:row.id.to_s).where("created_at > ?",10.minutes.ago).exists?
        raise ArgumentError,"Inspect the account record before supporting a link." unless inspected
        source.read(row)
      end
      raise ArgumentError,"An excluded record is final." if latest(row)=="Excluded"
      review=row.reviews.create!(user_id:user.id,decision:,basis:)
      AuditLog.record(user,c,"Account link reviewed",row.id,{decision:,basis:,review:review.id})
      summary(row)
    else
      raise ActiveRecord::RecordNotFound
    end
  end
end
