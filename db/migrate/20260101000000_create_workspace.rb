class CreateWorkspace < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations do |t|
      t.string :name, :jurisdiction
      t.string :slug, index:{unique:true}
      t.integer :retention, default: 365
      t.jsonb :settings, default:{}, null:false
      t.timestamps
    end
    create_table :users do |t|
      t.references :organization, foreign_key:true, null:false
      t.string :name, :role, :password_digest, :mfa_credential_id
      t.string :email, null:false, index:{unique:true}
      t.boolean :active, default:true
      t.integer :epoch, default:0
      t.datetime :last_login_at
      t.timestamps
    end
    create_table :invitations do |t|
      t.references :organization, foreign_key:true
      t.string :email, :role, :kind
      t.string :digest, index:{unique:true}
      t.datetime :expires_at, :accepted_at
      t.timestamps
    end
    create_table :cases do |t|
      t.references :organization, null:false, foreign_key:true
      t.references :owner, null:false, foreign_key:{to_table: :users}
      t.string :number, :title, :jurisdiction, :family, :priority, :classification, :provider
      t.date :incident
      t.text :description
      t.string :status, default:"Active"
      t.datetime :locked_at, :archived_at
      t.integer :retention
      t.jsonb :seeds, default:[]
      t.jsonb :tags, default:{}
      t.timestamps
      t.index [:organization_id,:number], unique:true
      t.index [:organization_id,:status,:updated_at]
    end
    create_table :case_memberships do |t|
      case_ref(t)
      t.references :user, foreign_key:true
      t.index [:case_id,:user_id], unique:true
    end
    create_table :audit_logs do |t|
      t.references :organization, foreign_key:true, null:false
      t.references :actor, foreign_key:{to_table: :users}
      t.references :case, foreign_key:true
      t.string :action, :resource, :ip, :agent, :previous, :sha256
      t.jsonb :details, default:{}
      t.timestamps
      t.index [:case_id,:created_at]
      t.index [:organization_id,:resource,:action]
    end
    create_table :evidence_items do |t|
      case_ref(t)
      t.references :user, foreign_key:true
      t.string :name, :source, :kind, :sha256, :storage_key
      t.integer :size
      t.jsonb :metadata, default:{}
      t.timestamps
      t.index [:case_id,:sha256]
    end
    create_table :transactions do |t|
      case_ref(t)
      t.references :evidence_item, foreign_key:true
      t.string :txid, :block_hash, :state, :normalized_hash
      t.integer :height, :bytes
      t.bigint :fee_sats
      t.datetime :time
      t.jsonb :inputs, :outputs, default:[]
      t.timestamps
      t.index [:case_id,:txid], unique:true
      t.index [:case_id,:height]
      t.index [:case_id,:time]
      t.index :inputs, using: :gin
      t.index :outputs, using: :gin
    end
    create_table :addresses do |t|
      case_ref(t)
      t.string :address, :script
      t.datetime :first_seen, :last_seen
      t.bigint :received, :sent, default:0
      t.integer :count, default:0
      t.index [:case_id,:address], unique:true
    end
    create_table :entity_labels do |t|
      t.references :organization, foreign_key:true
      t.string :address, :label, :category, :source, :confidence
      t.boolean :verified, default:false
      t.timestamps
      t.index [:organization_id,:address]
    end
    create_table :analysis_runs do |t|
      case_ref(t)
      t.references :user, foreign_key:true
      t.string :kind, :status, :sha256, :key
      t.integer :hop, :quality, default:0
      t.jsonb :config, :checkpoint, :snapshot, default:{}
      t.text :error
      t.jsonb :warnings, default:[]
      t.datetime :started_at, :completed_at
      t.timestamps
      t.index [:case_id,:key], unique:true
      t.index [:case_id,:status]
    end
    create_table :trace_paths do |t|
      t.references :analysis_run, foreign_key:true
      t.integer :hop
      t.string :txid, :parent, :address, :reason
      t.bigint :value
      t.integer :retained
      t.datetime :time
      t.index [:analysis_run_id,:parent,:hop]
    end
    [:findings,:cluster_edges,:observations,:case_notes].each do |name|
      create_table name do |t|
        case_ref(t)
        t.references :analysis_run, foreign_key:true
        t.references :user, foreign_key:true
        t.string :status, :title, :subject, :sha256
        t.jsonb :info, default:{}
        t.timestamps
        t.index [:case_id,:status]
        t.index [:case_id,:subject]
      end
    end
    create_table :reports do |t|
      case_ref(t)
      t.references :user, foreign_key:true
      t.string :title, :status, :sha256, :seal
      t.integer :version
      t.jsonb :snapshot, default:{}
      t.jsonb :reviews, default:[]
      t.datetime :locked_at
      t.timestamps
      t.index [:case_id,:version], unique:true
    end
    create_table :report_exports do |t|
      t.references :report, foreign_key:true
      t.string :format, :storage_key, :sha256, :status
      t.timestamps
    end
    create_table :experiments do |t|
      t.references :organization, foreign_key:true
      t.string :sha256
      t.jsonb :result, :dataset
      t.timestamps
    end
    reversible do |d|
      d.up do
        execute <<~SQL
          CREATE FUNCTION cf_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
          BEGIN RAISE EXCEPTION 'Sealed evidence cannot be changed'; END; $$;
          CREATE TRIGGER seal_audit BEFORE UPDATE OR DELETE ON audit_logs FOR EACH ROW EXECUTE FUNCTION cf_immutable();
          CREATE TRIGGER seal_evidence BEFORE UPDATE OR DELETE ON evidence_items FOR EACH ROW EXECUTE FUNCTION cf_immutable();
          CREATE TRIGGER seal_tx BEFORE UPDATE OR DELETE ON transactions FOR EACH ROW EXECUTE FUNCTION cf_immutable();
          CREATE TRIGGER seal_report BEFORE UPDATE OR DELETE ON reports FOR EACH ROW WHEN (OLD.locked_at IS NOT NULL) EXECUTE FUNCTION cf_immutable();
          CREATE TRIGGER seal_run BEFORE UPDATE OR DELETE ON analysis_runs FOR EACH ROW WHEN (OLD.status = 'Completed') EXECUTE FUNCTION cf_immutable();
        SQL
      end
      d.down {execute "DROP FUNCTION cf_immutable() CASCADE"}
    end
  end
  def case_ref(t)
    t.references :case, foreign_key:true, null:false
  end
end
