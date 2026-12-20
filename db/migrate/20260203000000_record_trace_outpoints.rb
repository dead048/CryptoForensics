class RecordTraceOutpoints < ActiveRecord::Migration[8.1]
  def change
    add_column :trace_paths,:output_index,:integer
    add_column :trace_paths,:spending_txid,:string
    add_index :trace_paths,[:analysis_run_id,:txid,:output_index],unique:true
  end
end
