class LedgerTx < ActiveRecord::Base
  self.table_name = "transactions"
  def payload
    as_json(except:[:case_id,:created_at,:updated_at,:id])
  end
end
