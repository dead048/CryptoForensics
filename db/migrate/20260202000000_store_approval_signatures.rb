class StoreApprovalSignatures < ActiveRecord::Migration[8.1]
  def change
    add_column :reports,:signature,:jsonb
  end
end
