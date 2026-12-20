class Workspace
  def self.events(scope)
    scope.includes(:actor).map{|e|e.as_json.merge("actor"=>e.actor.name)}
  end
  def self.summary(c)
    severity = c.findings.where(status:"Requires review").pluck(:info).group_by{|f|f["severity"]}.transform_values(&:size)
    c.as_json.merge("review_due"=>c.review_due,"overdue"=>c.overdue?,"owner"=>c.owner.name,"transactions"=>c.txs.count,"addresses"=>c.addresses.count,"quality"=>c.runs.where(status:"Completed").where.not(kind:"Trace").order(id: :desc).pick(:quality),"risks"=>severity,"files"=>c.files.count,"members"=>CaseMembership.where(case_id:c.id).pluck(:user_id))
  end
  def self.case_data(c)
    txs=c.txs.order(:time,:id).limit(2000).map(&:payload)
    summary(c).merge(accounts:AccountEvidence.new(c).panel,txs:,script_links:BitcoinFlow.new(txs).script_links,wallets:c.addresses.order(:id),labels:c.labels.order(:id),findings:c.findings.order(:id),clusters:c.edges.order(:id),observations:Observation.where(case_id:c.id),notes:CaseNote.where(case_id:c.id).order(id: :desc),runs:c.runs.summaries.order(id: :desc).map(&:summary),evidence:c.files.order(id: :desc),events:events(c.events.limit(250)),reports:Report.summaries.where(case_id:c.id).order(id: :desc).map(&:summary))
  end
  def self.activity(ids)
    txs=LedgerTx.where(case_id:ids).where("time >= ?",91.days.ago).pluck(:case_id,:time)
    wallets=Address.where(case_id:ids).where("first_seen >= ?",91.days.ago).pluck(:case_id,:first_seen)
    {payments:txs,addresses:wallets}
  end
  def self.home(u)
    org = u.organization
    cs = u.cases.order(updated_at: :desc).limit(200)
    ids = cs.map(&:id)
    findings = cs.flat_map{|c|c.findings.to_a}.sort_by{|f|-f.info["score"].to_i}
    {mfa_required:Authenticator.required?,activity:activity(ids),user:u.public_data,org:org.slice(:id,:name,:jurisdiction,:retention),users:User.where(organization_id:org.id).order(:id).map{|v|u.admin? ? v.public_data : v.slice(:id,:name,:role,:active)},cases:cs.map{|c|summary(c)},jobs:AnalysisRun.summaries.where(case_id:ids).order(id: :desc).limit(40).map(&:summary),findings:,reports:Report.summaries.where(case_id:ids).order(id: :desc).map(&:summary),events:events(AuditLog.where(case_id:ids).order(id: :desc).limit(100)),providers:org.settings.fetch("providers",%w[Demo Import Mempool Blockstream]),evaluation:org.settings["evaluation"],rules:Analysis::RULES.except(*Array(org.settings["disabled"])),seed:Bitcoin.demo_address(0),demo:CryptoForensics::DEMO,version:CryptoForensics::VERSION}
  end
end
