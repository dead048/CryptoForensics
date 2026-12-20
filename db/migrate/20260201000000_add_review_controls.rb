class AddReviewControls < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :authenticator, :text
    add_column :users, :last_otp_at, :bigint
    add_column :cases, :reviewed_at, :datetime
    add_column :cases, :hold_reason, :text
    add_index :analysis_runs, [:status, :updated_at]
    add_index :cases, [:organization_id, :reviewed_at]
  end
end
