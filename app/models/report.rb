class Report < ActiveRecord::Base
  scope :summaries, -> { select(column_names - %w[snapshot]) }
  def summary = as_json(except: :snapshot)
end
