class AnalysisRun < ActiveRecord::Base
  belongs_to :user
  scope :summaries, -> { select(column_names - %w[snapshot key]) }
  belongs_to :dossier, foreign_key: :case_id
  def progress
    checkpoint.slice("fetched","sources","errors","fallbacks","pages","added","history_end").merge("pending"=>Array(checkpoint["queue"]).length)
  end
  def summary
    data=as_json(except:%i[checkpoint snapshot key])
    data["collection"]=progress if kind=="Expansion"
    data
  end
end
