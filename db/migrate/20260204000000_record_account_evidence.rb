class RecordAccountEvidence < ActiveRecord::Migration[8.1]
  def change
    add_column :cases, :account_scope, :uuid, null:false, default: -> { "gen_random_uuid()" }
    create_table :account_links do |t|
      t.references :case, null:false, foreign_key:true
      t.references :user, null:false, foreign_key:true
      t.references :evidence_item, null:false, foreign_key:true, index:{unique:true}
      t.string :issuer, :institution, :fingerprint, :digest, :txid, :address, null:false
      t.integer :vout, null:false
      t.bigint :sats, null:false
      t.datetime :issued_at, :expires_at, null:false
      t.boolean :training, null:false
      t.timestamps
      t.index [:case_id,:digest], unique:true
      t.index [:case_id,:txid,:vout]
    end
    create_table :account_reviews do |t|
      t.references :account_link, :user, null:false, foreign_key:true
      t.string :decision, :basis, null:false
      t.timestamps
    end
    reversible do |d|
      d.up do
        %w[account_links account_reviews].each do |name|
          execute "CREATE TRIGGER seal_#{name} BEFORE UPDATE OR DELETE ON #{name} FOR EACH ROW EXECUTE FUNCTION cf_immutable()"
        end
      end
    end
  end
end
