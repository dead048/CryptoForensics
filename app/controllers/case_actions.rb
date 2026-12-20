module CaseActions
  private
  def case_request
    _,id,group,item,child=@parts
    return @post ? create_case : @me.cases.map{|c| Workspace.summary(c)} unless id
    @c=@me.cases.find(id)
    if !@post
      return read_case(group,item,child)
    end
    ability = case group
    when "settings","members","retention" then :manage
    when "findings","clusters","notes" then :review
    when "reports" then item ? (child=="export" ? :export : :approve) : :edit
    when "accounts" then (!item || item=="request") ? :manage : :approve
    when "evidence" then item ? :read : :edit
    when "verify" then :read
    else :edit
    end
    deny unless @me.permits?(@c,ability)
    return preview_upload if group=="preview"
    return AddressScreen.apply(@c,@me,@body) if group=="correlate"
    if group=="evidence" && item
      deny if @me.role=="Auditor"
      file=@c.files.find(item)
      bytes=Integrity.read(file)
      audit("Evidence downloaded",file.id,{hash:file.sha256})
      return send_data(bytes,filename:file.name,type:"application/octet-stream",disposition:"attachment")
    end
    if group=="reports" && child=="export"
      r=Report.where(case_id:@c.id).find(item)
      deny if @me.role=="Auditor" && !r.locked_at
      return export_report(r)
    end
    result=@c.with_lock do
      raise ArgumentError,"Case is locked." if !@c.active? && !%w[settings verify retention].include?(group)
      value = case group
      when "settings","members" then update_settings
      when "seeds","intake" then intake
      when "accounts"
        deny unless @me.reload.permits?(@c,ability)
        AccountEvidence.new(@c).perform(@me,@body,item,child)
      when "expand" then HistoryCollector.start(@c,@me,@body)
      when "retention" then review_retention
      when "evidence","import" then upload(group)
      when "notes" then write_note
      when "osint" then add_osint
      when "tags" then tag
      when "analysis","runs","traces" then run_action(group,item)
      when "clusters","findings" then decision(group,item)
      when "reports"
        item ? Reporting.review(@c,@me,Report.where(case_id:@c.id).find(item),@body).summary : Reporting.create(@c,@me,@body).summary
      when "verify"
        @c.files.each{|f|Integrity.read(f)}
        audit("Evidence hashes verified",@c.id,{count:@c.files.count})
        {verified:@c.files.count}
      when "export"
        audit("Dataset exported",required("resource",60))
        {recorded:true}
      else raise ActiveRecord::RecordNotFound
      end
      @c.touch if @c.active? && group!="verify"
      value
    end
    if result.is_a?(AnalysisRun)
      InvestigationJob.enqueue(result)
      return result.summary
    end
    result
  end
  def read_case(group,item,child)
    c=@c
    return Workspace.case_data(c) unless group
    case group
    when "members" then CaseMembership.where(case_id:c.id).to_a
    when "transactions" then item ? c.txs.find_by!(txid:item).payload : c.txs.order(:time).map(&:payload)
    when "addresses" then item ? c.addresses.find_by!(address:item) : c.addresses.to_a
    when "blocks" then c.txs.distinct.pluck(:block_hash,:height,:time).map{|h,n,t|{hash:h,height:n,time:t}}
    when "seeds" then c.seeds
    when "artifacts","evidence" then c.files.to_a
    when "custody" then Workspace.events(c.events)
    when "findings","risk-scores" then c.findings.to_a
    when "clusters" then c.edges.to_a
    when "notes" then CaseNote.where(case_id:c.id).to_a
    when "accounts" then AccountEvidence.new(c).panel
    when "osint" then Observation.where(case_id:c.id).to_a
    when "reports"
      rs=Report.where(case_id:c.id)
      item ? rs.find(item) : rs.summaries.map(&:summary)
    when "runs","analysis","traces"
      return c.runs.summaries.map(&:summary) unless item
      run=c.runs.find(item)
      return TracePath.where(analysis_run_id:run.id).order(:hop,:id).to_a if child=="paths"
      return run.snapshot if child=="snapshot"
      run.summary.merge(results:Finding.where(analysis_run_id:run.id),edges:ClusterEdge.where(analysis_run_id:run.id))
    when "graph"
      rel=c.txs.order(:time)
      if params[:address].present?
        q=[{address:Bitcoin.seed(params[:address])}].to_json
        rel=rel.where("inputs @> ? OR outputs @> ?",q,q)
      end
      rel=rel.where("time >= ?",Date.iso8601(params[:from])) if params[:from].present?
      rel.map(&:payload)
    else raise ActiveRecord::RecordNotFound
    end
  end
  def audit(action,id=nil,details={}) = AuditLog.record(@me,@c,action,id,details)
  def seeds
    list=Array(@body["seeds"]).map{|v|Bitcoin.seed(v)}.uniq
    raise ArgumentError,"Up to 50 seeds per collection" if list.size>50
    list
  end
  def create_case
    deny unless @me.lead?
    ChainAdapter.for(@body.fetch("chain","Bitcoin"))
    provider=required("provider",20)
    deny unless @org.settings.fetch("providers",%w[Demo Import Mempool Blockstream]).include?(provider) && (provider!="Demo" || CryptoForensics::DEMO)
    owner=User.where(organization_id:@org.id,active:true).find(@body["owner_id"].presence||@me.id)
    run=nil
    c=Dossier.transaction do
      record=Dossier.create!(@body.slice("number","title","priority","family","classification","jurisdiction","incident","description").merge(organization_id:@org.id,owner:,provider:,seeds:seeds,retention:@org.retention))
      CaseMembership.create!(case_id:record.id,user_id:owner.id)
      AuditLog.record(@me,record,"Case created",record.number,record.as_json)
      run=InvestigationJob.create_run(record,@me,"Ingestion") if record.seeds.any? && provider!="Import"
      record
    end
    InvestigationJob.enqueue(run) if run
    c
  end
  def review_retention
    reason=required("reason",500)
    action=required("action")
    case action
    when "hold" then @c.update!(hold_reason:reason)
    when "release"
      raise ArgumentError,"No hold in place" unless @c.hold_reason.present?
      @c.update!(hold_reason:nil)
    when "extend" then @c.update!(reviewed_at:Time.current)
    else raise ArgumentError,"Unknown retention action"
    end
    audit("Retention #{action}",@c.id,{reason:,due:@c.review_due})
    {due:@c.review_due}
  end
  def update_settings
    before=@c.as_json
    if @body["status"].present?
      status=@body["status"]
      raise ArgumentError,"Release the preservation hold before archiving" if status=="Archived" && @c.hold_reason.present?
      raise ArgumentError,"Invalid status" unless %w[Active Locked Archived].include?(status)
      raise ArgumentError,"Finish or cancel active jobs before locking." if @c.runs.where(status:%w[Running Queued Paused]).exists?
      @c.update!(status:,locked_at:status=="Active" ? nil : Time.current,archived_at:status=="Archived" ? Time.current : nil)
      audit("Case #{status.downcase}",@c.id,{before:before["status"],reason:required("reason")})
    else
      raise ArgumentError,"Unlock this case first" unless @c.active?
      attrs=@body.slice("title","priority","family","description","jurisdiction","classification","retention","owner_id")
      users=User.where(organization_id:@org.id,active:true)
      users.find(attrs["owner_id"]) if attrs.key?("owner_id")
      raise ArgumentError,"Use 1–36,500 days" if attrs.key?("retention") && !(1..36500).cover?(Integer(attrs["retention"]))
      @c.update!(attrs)
      if @body["members"]
        ids=users.where(id:@body["members"]).ids | [@c.owner_id]
        CaseMembership.where(case_id:@c.id).delete_all
        ids.each{|user_id|CaseMembership.create!(case_id:@c.id,user_id:)}
      end
      audit("Case settings updated",@c.id,{before:,after:@c.as_json,members:@body["members"]})
    end
    @c
  end
  def intake
    incoming=seeds
    raise ArgumentError,"Add a Bitcoin address or transaction ID" if incoming.empty?
    tags=@c.tags
    incoming.each{|s|tags[s]=@body["label"]} if @body["label"].present?
    @c.update!(seeds:@c.seeds | incoming,tags:)
    audit("Seeds added",@c.id,{seeds:incoming})
    return @c if @c.provider=="Import"
    InvestigationJob.create_run(@c,@me,"Ingestion",{},request.headers["Idempotency-Key"])
  end
  def preview_upload
    p=Collection.preview(@body)
    {count:p.values.flatten.size,hash:Integrity.hash(@body["content"]),sample:p.values.flatten.first(3)}
  end
  def upload(group)
    name,bytes=Collection.file(@body)
    return Integrity.capture(@c,@me,name,required("source",256),"Upload",bytes) if group=="evidence"
    raise ArgumentError,"Preview the same file first" unless Integrity.hash(bytes)==@body["hash"]
    data=Collection.preview(@body)
    if data[:seeds].any?
      Integrity.capture(@c,@me,name,"Investigator","CSV seeds",bytes)
      @body["seeds"]=data[:seeds]
      return intake
    end
    raise ArgumentError,"Create an Import case to keep imported transactions separate." unless @c.provider=="Import"
    Collection.persist(@c,@me,JSON.parse(bytes),bytes,name)
    @c.update!(seeds:[data[:transactions].first[:txid]]) if @c.seeds.empty?
    InvestigationJob.create_run(@c,@me,"Ingestion")
  end
  def tag
    ids=Array(@body["ids"])
    raise ArgumentError,"Select transactions or addresses" if ids.empty?
    tag=required("tag",60)
    @c.update!(tags:@c.tags.merge(ids.index_with{tag}))
    audit("Tags changed",tag,{ids:})
    @c.tags
  end
  def write_note
    note=CaseNote.create!(case_id:@c.id,user_id:@me.id,title:required("body"),status:@body["status"]||"Open",subject:@body["subject"])
    audit("Note added",note.id)
    note
  end
  def add_osint
    data=@body.slice("url","type","published","accessed","title","quote","subject","confidence","notes")
    url!(required("url",2048))
    %w[quote title subject type confidence accessed].each{|k|required(k)}
    %w[published accessed].each{|k|Date.iso8601(data[k]) if data[k].present?}
    raise ArgumentError,"Invalid confidence" unless %w[Low Medium High].include?(data["confidence"])
    record=Observation.create!(case_id:@c.id,user_id:@me.id,title:data["title"],subject:data["subject"],info:data,status:"Analyst observation",sha256:Integrity.hash(data))
    audit("OSINT source recorded",record.id,{sha256:record.sha256,link:record.subject})
    record
  end
  def run_action(group,item)
    kind=group=="traces" ? "Trace" : "Analysis"
    return InvestigationJob.create_run(@c,@me,kind,@body,request.headers["Idempotency-Key"]) unless item
    r=@c.runs.find(item)
    op=required("action")
    if op=="clone"
      raise ArgumentError,"Only completed runs can be cloned" unless r.status=="Completed"
      return InvestigationJob.create_run(@c,@me,%w[Ingestion Expansion].include?(r.kind) ? "Analysis" : r.kind,{},original:r)
    elsif op=="save"
      raise ArgumentError,"Complete the trace first" unless r.status=="Completed" && r.kind=="Trace"
      f=Finding.create!(case_id:@c.id,user_id:@me.id,title:required("title",160),subject:r.config["seed"],status:"Requires review",info:{rule:"Manual trace",score:0,severity:"Low",explanation:required("reason"),trace:r.id,confidence:r.quality,warning:"Review the full path and collection boundaries."})
      audit("Trace finding saved",f.id,{run:r.id})
      return f
    end
    transitions={"pause"=>[%w[Running Queued],"Paused"],"resume"=>[%w[Paused Failed],"Queued"],"cancel"=>[%w[Queued Running Paused Failed],"Cancelled"]}
    from,to=transitions[op]
    raise ArgumentError,"Job has changed. Refresh to see available actions." unless from&.include?(r.status)
    r.update!(status:to,error:nil,completed_at:nil)
    audit("Job #{op}",r.id)
    r
  end
  def decision(group,id)
    row=(group=="clusters" ? @c.edges : @c.findings).find(id)
    old=row.status
    state=required("status")
    raise ArgumentError,"Invalid decision" unless ["Accepted","Rejected","Unresolved","Under review","Requires review"].include?(state)
    entry={actor:@me.name,at:Time.current.iso8601,prior:old,decision:state,reason:required("reason")}
    row.update!(status:state,info:row.info.merge(decisions:Array(row.info["decisions"])+[entry]))
    audit("#{group.singularize.capitalize} #{state.downcase}",row.id,entry.merge(tx:row.subject))
    row
  end
  def export_report(r)
    fmt=required("format",8)
    bytes=Reporting.export(r,fmt)
    props=Integrity.store(@c,bytes)
    record=ReportExport.create!(report_id:r.id,format:fmt,status:r.status,**props)
    audit("Report exported",r.id,{format:fmt,hash:record.sha256})
    response.set_header("X-File-SHA256",record.sha256)
    send_data(bytes,filename:"#{@c.number}-v#{r.version}.#{fmt}",type:"application/octet-stream",disposition:"attachment")
  end
end
