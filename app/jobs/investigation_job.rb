class InvestigationJob
  include Sidekiq::Job
  sidekiq_options retry: 2
  def self.create_run(c,user,kind,params={},key=nil,original:nil)
    existing = c.runs.find_by(key:key) if key.present?
    return existing if existing
    config = original&.config || Analysis.config(c,params)
    config=config.merge("app"=>CryptoForensics::VERSION, "flow_version"=>BitcoinFlow::VERSION)
    config=config.merge("all_collected"=>true) if kind=="Ingestion" || original&.kind=="Ingestion"
    snap = original&.snapshot || (kind=="Ingestion" ? {"seeds"=>c.seeds} : Analysis.snapshot(c))
    raise ArgumentError,"Collect transactions before starting analysis" if kind!="Ingestion" && snap["txs"].blank?
    digest = Integrity.hash(snap)
    active = c.runs.where(status:%w[Queued Running Paused],kind:,sha256:digest).find_by(config:)
    return active if active
    quality,warnings = original ? [original.quality,original.warnings] : Analysis.quality(c,snap) unless kind=="Ingestion"
    r = c.runs.create!(user:,kind:,status:"Queued",config:,key:,snapshot:snap,sha256:digest,quality:quality||0,warnings:warnings||[])
    AuditLog.record(user,c,"#{kind} queued",r.id,{config:,snapshot:digest})
    r
  end
  def self.enqueue(run)
    return unless run.status=="Queued"
    perform_async(run.id)
  rescue RedisClient::Error,Redis::BaseError
    run.update!(status:"Failed",error:"Queue unavailable. Retry when Redis is online.")
  end
  def perform(id)
    r = AnalysisRun.find(id)
    c,user = r.dossier,r.user
    c.with_lock do
      r.reload
      return unless r.status=="Queued" && c.active?
      raise ArgumentError,"Requester no longer authorized" unless user.permits?(c,:edit)
      r.update!(status:"Running",started_at:r.started_at||Time.current,error:nil)
    end
    if r.kind=="Expansion"
      loop do
        result=HistoryCollector.new(r).step
        return if result==:halt
        break if result==:finished
      end
    elsif r.kind=="Ingestion"
      Collection.ingest(c,user,r.snapshot.fetch("seeds"))
    end
    loop do
      finished = c.with_lock do
        r.reload
        return unless c.active? && r.status=="Running"
        if %w[Expansion Ingestion].include?(r.kind)
          snapshot=Analysis.snapshot(c)
          snapshot["collection"]=r.progress if r.kind=="Expansion"
          quality,warnings=Analysis.quality(c,snapshot)
          r.update!(snapshot:,sha256:Integrity.hash(snapshot),quality:,warnings:)
        end
        done = r.kind=="Trace" ? Traversal.hop(r) : (Analysis.call(r);true)
        if done
          r.update!(status:"Completed",completed_at:Time.current)
          AuditLog.record(user,c,"#{r.kind} completed",r.id,{hash:r.sha256,quality:r.quality,hops:r.hop})
          c.touch
        end
        done
      end
      break if finished
      sleep 0.45 unless Rails.env.test?
    end
  rescue BlockchainProviders::Throttled
    c.with_lock do
      return unless r.reload.status=="Running"
      r.update!(status:"Queued",error:"Provider rate limit. Automatically retrying within one minute.")
    end
    self.class.perform_in(62-Time.now.sec,id)
  rescue StandardError => e
    Rails.logger.error({event:"job_failure",run:id,exception:e.class.name,location:e.backtrace.first}.to_json)
    warn e.full_message if Rails.env.development?
    c&.with_lock do
      if r.reload.status=="Running" || r.status=="Queued"
        message = e.is_a?(BlockchainProviders::Failure) || e.is_a?(ArgumentError) ? e.message : "Collection or processing failed. Check provider data and retry."
        r.update!(status:"Failed",error:message,quality:0,completed_at:Time.current)
        AuditLog.record(user,c,"#{r.kind} failed",r.id,{error:message})
      end
    end
  end
end
