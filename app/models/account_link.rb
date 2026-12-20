class AccountLink < ActiveRecord::Base
  belongs_to :evidence_item
  has_many :reviews, -> { order(:id) }, class_name:"AccountReview"
end
