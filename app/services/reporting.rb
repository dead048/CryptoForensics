class Reporting
  LIMIT = "Clustering, attribution and risk scores are probabilistic indicators requiring human validation. Shared custody, change and collaborative payments can create false links. Address activity cannot establish a natural person's identity. Privacy coins and cross-chain transfers are outside scope. Values are observed outputs, not proceeds attributed to any party."
  SECTIONS = %w[Transactions Findings Clusters OSINT Evidence Custody Graph Timeline Notes]
  def self.create(c,user,p)
    chosen = Array(p["sections"]||SECTIONS) & SECTIONS
    title = p["title"].to_s.strip
    raise ArgumentError,"Enter a report title" unless title.length.between?(1,160)
    range = %w[from to].map{|k| Date.iso8601(p[k]) if p[k].present?}
    raise ArgumentError,"Invalid dates" if range.all? && range[0]>range[1]
    within = ->(t){ (!range[0] || t && t.to_date>=range[0]) && (!range[1] || t && t.to_date<=range[1]) }
    txs = c.txs.order(:time,:id).select{|t|within.call(t.time)}.map(&:payload)
    findings = c.findings.order(:id)
    findings = findings.where(id:p["findings"]) if p.key?("findings")
    findings = findings.select{|f|within.call(f.info["time"])}
    version = Report.where(case_id:c.id).maximum(:version).to_i+1
    body = {case:c.as_json,version:,created:Time.current.iso8601,application:CryptoForensics::VERSION,author:user.name,title:,scope:p["scope"].presence||c.description,audience:p["audience"],disclaimer:p["disclaimer"],conclusion:p["conclusion"],limitations:LIMIT,range:,sections:chosen,run:c.current_run&.summary,provider:c.provider,errors:c.runs.where(status:"Failed").pluck(:error),rules:Analysis::RULES,labels:c.labels.as_json}
    body[:transactions]=txs if chosen.include?("Transactions")
    if chosen.include?("Findings")
      body[:findings]=findings.as_json
      traces=findings.filter_map{|row|row.info["trace"]}.uniq
      body[:traces]=c.runs.where(id:traces,kind:"Trace",status:"Completed").map do |run|
        run.summary.merge("paths"=>TracePath.where(analysis_run_id:run.id).order(:hop,:id).as_json)
      end
    end
    body[:clusters]=c.edges.as_json if chosen.include?("Clusters")
    body[:observations]=Observation.where(case_id:c.id).as_json if chosen.include?("OSINT")
    if chosen.include?("OSINT")
      body[:account_links]=AccountEvidence.new(c).snapshot.select{|r| within.call(c.txs.find_by!(txid:r["txid"]).time)}
    end
    body[:evidence]=c.files.as_json if chosen.include?("Evidence")
    body[:custody]=Workspace.events(c.events) if chosen.include?("Custody")
    body[:flow]=FlowExhibit.capture(txs) if chosen.include?("Graph")
    body[:timeline]=txs.map{|t|[t["time"],t["txid"],t["outputs"].sum{|o|o["value"]}]} if chosen.include?("Timeline")
    body[:notes]=CaseNote.where(case_id:c.id).as_json if chosen.include?("Notes")
    json=body.as_json
    report=Report.create!(case_id:c.id,user_id:user.id,status:"Draft",version:,title:,snapshot:json,sha256:Integrity.hash(json))
    AuditLog.record(user,c,"Draft report created",report.id,{hash:report.sha256,version:})
    report
  end
  def self.review(c,user,r,p)
    raise ArgumentError,"Report is locked" if r.locked_at
    state = p["status"]
    raise ArgumentError,"Invalid review" unless ["Approved","Changes requested","Rejected","Comment"].include?(state)
    raise ArgumentError,"A different reviewer must approve your report" if r.user_id==user.id && state=="Approved"
    raise ArgumentError,"Review note required" if p["reason"].blank?
    raise ArgumentError,"Snapshot verification failed" unless Integrity.hash(r.snapshot)==r.sha256
    reviews = r.reviews+[{name:user.name,user_id:user.id,time:Time.current.iso8601,decision:state,reason:p["reason"]}.as_json]
    if state=="Approved"
      if r.snapshot.key?("account_links")
        from,to=Array(r.snapshot["range"]).map{|date|Date.iso8601(date) if date}
        current=AccountEvidence.new(c).snapshot.select do |row|
          day=c.txs.find_by!(txid:row["txid"]).time.to_date
          (!from || day>=from) && (!to || day<=to)
        end
        raise ArgumentError,"Account records changed. Prepare a fresh draft." unless current==r.snapshot["account_links"]
      end
      r.locked_at = Time.current
      r.seal = Integrity.hash([r.sha256,reviews])
      r.signature = ApprovalSignature.sign(r.seal)
    end
    r.update!(reviews:,status:state=="Comment" ? r.status : state)
    AuditLog.record(user,c,"Report review",r.id,{status:state,seal:r.seal,review:reviews.last})
    r
  end
  def self.sections(r)
    s=r.snapshot
    c=s["case"]
    run=s["run"]||{}
    cfg=run["config"]||{}
    fs=Array(s["findings"])
    title={"Case identification"=>["#{c['number']} | #{c['title']} | #{c['jurisdiction']} | #{c['classification']}","#{s['author']} | #{s['created']} | #{s['audience']}","Provider: #{s['provider']} | #{s['provider']=='Demo' ? 'Fictional demonstration data' : 'Bitcoin mainnet'}"],
      "Executive summary"=>["#{fs.length} selected observations. #{fs.count{|f|f['status']=='Accepted'}} accepted, #{fs.count{|f|f['status']=='Rejected'}} rejected. #{Array(s['transactions']).length} transaction records included. Risk describes review priority."],
      "Scope and questions"=>[s["scope"],"Range: #{s['range'].map{|v|v||'open'}.join(' to ')} (UTC). Dates apply to transactions, timeline and selected findings. Custody, decisions and source registers preserve full context."],
      "Seed identifiers"=>c["seeds"],
      "Collection and methodology"=>["Run #{run['id']} | #{cfg['provider_version']} | #{run['started_at']} to #{run['completed_at']}", "Snapshot: #{run['sha256']}","Data quality: #{run['quality'] || 'unassessed'} | #{Array(run['warnings']).join('; ')}",*s['errors'],"Scoring model #{cfg['model']}. Add the listed inputs, cap at 100 and multiply by data quality. Confidence is discounted independently.","Parameters: #{cfg.except('rules').to_json}",*cfg.fetch('rules',{}).map{|k,v|name,description,caveat,base=s['rules'][k]; "#{name} v#{v} | Base #{base}. #{description} #{caveat}"}],
      "Label register"=>s["labels"].map{|l|"#{l['label']} | #{l['category']} | #{l['verified'] ? 'Verified label' : 'Unverified label'} | #{l['confidence']}\n#{l['address']} | #{l['source']}"}}
    if s["findings"]
      title["Derived observations and decisions"]=fs.map do |f|
        i=f["info"]
        ["##{f['id']}   #{f['title']}   /   #{f['status']}   /   #{i['severity']} #{i['score']}/100",
         "#{f['subject']} | Artifact #{i['evidence']} | #{i['time']} | Rule #{i['rule']} #{i['version']}",
         "#{i['explanation']} #{i['warning']} Confidence #{i['confidence']}%.",
         "Score components: #{i['signals']&.map{|k,v|"#{k} +#{v}"}&.join(', ')}. Linked observations: #{Array(i['sources']).join(', ')}.",
         *Array(i['decisions']).map{|d|"#{d['actor']} | #{d['at']} | #{d['decision']} | #{d['reason']}"}].join("\n")
      end
    end
    credits=Array(s["account_links"]).group_by{|r| r.values_at("txid","vout","address","sats")}
    Array(s["traces"]).each do |trace|
      title["Trace ##{trace['id']} | supporting paths"]=["Frozen snapshot #{trace['sha256']}","Parameters #{trace['config'].to_json}"]+trace["paths"].map do |row|
        matches=Array(credits[row.values_at("txid","output_index","address","value")])
        note=matches.empty? ? "" : "\nAccount evidence at draft creation | "+matches.map{|link|"##{link['id']} #{link['status']}"}.join(", ")
        "Hop #{row['hop']} | #{row['txid']}:#{row['output_index']||'unrecorded'} | #{row['value']} sat | #{row['reason']}\n#{row['address']||'Script'} | Recorded spender #{row['spending_txid']||'unavailable'}#{note}"
      end
    end
    title["Cluster hypotheses"]=s["clusters"].map{|r|i=r["info"]; "Edge #{r['id']} | #{r['status']} | #{i['confidence']}% | #{i['members'].join(' and ')}\n#{r['subject']} | #{i['warning']}\n#{Array(i['decisions']).map{|d|"#{d['actor']} #{d['at']} | #{d['decision']} | #{d['reason']}"}.join("\n")}"} if s["clusters"]
    title["Analyst observations and sources"]=s["observations"].map{|r|i=r["info"]; "##{r['id']} #{r['title']} | #{i['type']} | #{i['confidence']} confidence\n#{i['url']} | Published #{i['published']} | Accessed #{i['accessed']}\n#{i['quote']}\nLinked to #{r['subject']} | #{i['notes']}\nSHA-256 #{r['sha256']}"} if s["observations"]
    title["Payment flow | first 40 connections"]=s["graph"].map{|a,b,v,id|"#{a} --> #{b}\n#{Bitcoin.btc(v)} BTC output | #{id}"} if s["graph"]
    title["Payment flow register"]=FlowExhibit.records(s["flow"]) if s["flow"]
    title["Payment timeline"]=s["timeline"].map{|t,id,v|"#{t || 'Unconfirmed'} | #{Bitcoin.btc(v)} BTC | #{id}"} if s["timeline"]
    title["Transaction records"]=s["transactions"].map do |t|
      ["#{t['txid']} | #{t['state']}","#{t['time']} | Block #{t['height']} | Fee #{t['fee_sats']} sat | Artifact #{t['evidence_item_id']}",
       *%w[inputs outputs].flat_map{|k|t[k].map{|io|"#{k.singularize} #{io['index']}   #{io['address']||'No address'}   #{io['value']} sat"}},
       "Normalized SHA-256 #{t['normalized_hash']}"].join("\n")
    end if s['transactions']
    if s["account_links"].present?
      title["Custodian records · restricted details omitted"]=["An account credit does not identify the sender or establish control of a wallet. Status at draft creation only."]+s["account_links"].map do |link|
        review=link["history"].last
        ["##{link['id']} | #{link['institution']} | #{link['training'] ? 'Fictional training data' : 'Signed receipt'} | #{link['status']}",
         "#{link['txid']}:#{link['vout']} | #{link['address']} | #{link['sats']} sat",
         "Evidence ##{link['evidence_item_id']} | SHA-256 #{link['evidence_hash']} | Valid until #{link['expires_at']}",
         review && "Reviewer ##{review['user_id']} | #{review['decision']} | #{review['basis']} | #{review['created_at']}"].compact.join("\n")
      end
    end
    title["Evidence manifest"]=s["evidence"].map{|e|"##{e['id']} | #{e['name']} | #{e['size']} bytes | #{e['source']}\n#{e['created_at']} | Collector ##{e['user_id']} | #{e['metadata']}\nSHA-256 #{e['sha256']}"} if s["evidence"]
    title["Chain of custody"]=s["custody"].reverse.map{|e|"#{e['created_at']} | #{e['actor']} | #{e['action']} | #{e['resource']}\n#{e['sha256']}"} if s["custody"]
    title["Notes"]=s["notes"].map{|n|"#{n['created_at']} | #{n['status']} | #{n['title']}"} if s["notes"]
    title["Limitations"]=[LIMIT,"Inputs cannot be allocated to specific outputs without independent evidence.",s["disclaimer"]]
    title["Analyst conclusions"]=[s["conclusion"].presence||"No conclusions submitted."]
    title["Review and manifest"]=["Version #{r.version} | #{r.status} | CryptoForensics #{s['application']} | #{s['created']}", "Report snapshot SHA-256 #{r.sha256}",*r.reviews.map{|v|"#{v['name']} | #{v['time']} | #{v['decision']} | #{v['reason']}"},"Approval seal: #{r.seal||'Pending'}"]
    title["Approval signature"]=[r.signature.to_json] if r.signature
    title
  end
  def self.export(r,fmt)
    raise ArgumentError,"Snapshot verification failed" unless Integrity.hash(r.snapshot)==r.sha256
    raise ArgumentError,"Review seal mismatch" if r.locked_at && Integrity.hash([r.sha256,r.reviews])!=r.seal
    title = "#{r.title} | v#{r.version} | #{r.status}"
    case fmt
    when "json" then JSON.pretty_generate(r.as_json)
    when "html"
      esc = ->(s){ERB::Util.html_escape(s.to_s)}
      "<!doctype html><meta charset=utf-8><title>#{esc.call(title)}</title><style>body{font:14px/1.6 system-ui;max-width:900px;margin:5% auto;color:#152742;overflow-wrap:anywhere}h2{border-top:1px solid #ccc}</style><h1>#{esc.call(title)}</h1>"+sections(r).map{|k,lines|"<h2>#{esc.call(k)}</h2>"+lines.map{|l|"<p>#{esc.call(l)}</p>"}.join}.join
    when "csv"
      CSV.generate do |csv|
        csv << %w[section record]
        sections(r).each{|k,lines|lines.each{|l|csv << [k,l.to_s.match?(/\A\s*[-+=@]/) ? "'#{l}" : l]}}
      end
    when "pdf"
      pdf = Prawn::Document.new(page_size:"A4",margin:46)
      txt = ->(v){v.to_s.encode("Windows-1252",invalid: :replace,undef: :replace).force_encoding("Windows-1252").encode("UTF-8")}
      fonts=ENV.fetch("REPORT_FONT_DIR","/usr/share/fonts/truetype/dejavu")
      if File.exist?("#{fonts}/DejaVuSans.ttf")
        pdf.font_families.update("Report"=>{normal:"#{fonts}/DejaVuSans.ttf",bold:"#{fonts}/DejaVuSans-Bold.ttf"})
        pdf.font("Report")
        txt = ->(v){v.to_s}
      end
      pdf.fill_color "1759CF"
      pdf.text "CRYPTOFORENSICS   /   INVESTIGATIVE REPORT",size:11,style: :bold
      pdf.move_down 110
      pdf.fill_color "162B49"
      pdf.text txt.call(title),size:26,style: :bold
      pdf.move_down 30
      pdf.text txt.call(sections(r).values.first.join("\n")),leading:6
      pdf.move_down 40
      pdf.text "SHA-256   /   #{r.sha256}",size:9
      pdf.move_down 20
      pdf.text LIMIT,size:10,leading:4
      FlowExhibit.diagram(pdf,r.snapshot["flow"])
      pdf.start_new_page
      sections(r).each do |section,lines|
        pdf.start_new_page if pdf.cursor<80
        pdf.fill_color "1652AE"
        pdf.text txt.call(section),size:14,style: :bold
        pdf.fill_color "162B49"
        pdf.move_down 6
        lines.compact.each do |l|
          pdf.start_new_page if pdf.cursor<65
          pdf.text txt.call(l),size:9,leading:2
          pdf.move_down 7
        end
        pdf.move_down 10
      end
      pdf.number_pages "CryptoForensics   /   <page> of <total>",at:[0,-14],size:8
      pdf.render
    else raise ArgumentError,"Unsupported export format"
    end
  end
end
