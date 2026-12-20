class Dossier < ActiveRecord::Base
  self.table_name = "cases"
  belongs_to :organization
  belongs_to :owner, class_name:"User"
  validates :title,:number,:jurisdiction,:classification,:incident, presence:true
  validates :priority, inclusion:{in:%w[Low Medium High Critical]}
  validates :provider, inclusion:{in:%w[Demo Mempool Blockstream Import]}
  validates :number, format:{with:/\A[A-Za-z0-9_.-]{1,48}\z/}
  def review_due = (reviewed_at || created_at) + (retention || organization.retention).days
  def overdue? = hold_reason.blank? && review_due <= Time.current
  def active? = status=="Active"
  def txs = LedgerTx.where(case_id:id)
  def runs = AnalysisRun.where(case_id:id)
  def events = AuditLog.where(case_id:id).order(id: :desc)
  def files = EvidenceItem.where(case_id:id)
  def addresses = Address.where(case_id:id)
  def labels = EntityLabel.where(organization_id:,address:addresses.select(:address))
  def current_run = runs.where(status:"Completed").where.not(kind:"Trace").order(:id).last
  def current_run_id = runs.where(status:"Completed").where.not(kind:"Trace").order(id: :desc).pick(:id)
  def findings = Finding.where(case_id:id,analysis_run_id:[nil,current_run_id])
  def edges = ClusterEdge.where(case_id:id,analysis_run_id:current_run_id)
end
