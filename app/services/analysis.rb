class Analysis
  RULES = {
    "split"=>["Rapid splitting","Multiple outputs within 60 minutes of receipt.","Treasury payouts and change can resemble splitting.",55],
    "multi"=>["Common input ownership","Distinct addresses supplied inputs together.","Shared custody or collaborative spending can link independent parties.",32],
    "change"=>["Candidate change output","A smaller first-seen output shares the input script type.","Payments to new recipients may have the same script type.",8],
    "peel"=>["Peeling chain detected","Consecutive two-output spends retain a larger branch.","Regular disbursements may form the same pattern.",58],
    "fanin"=>["Consolidation pattern","At least three inputs fund one output.","Routine wallet consolidation is common.",36],
    "fanout"=>["Fan-out pattern","Four or more outputs in one transaction.","Batch payments can have many recipients.",24],
    "dormant"=>["Dormant funds moved","An observed output was spent after seven days or more.","Long holding periods are common.",16],
    "high"=>["High-value transfer","Outputs total at least 5 BTC.","Large value alone gives little context.",36],
    "mixer"=>["Possible CoinJoin activity","Three or more inputs with three equal-value outputs.","Equal-value payouts are also used for payroll.",78],
    "service"=>["Possible service interaction","Output matches a verified service label.","Service deposits do not identify the account holder.",34],
    "cashout"=>["Potential cash-out endpoint","Output matches a verified exchange label.","A deposit does not establish conversion to fiat.",52],
    "report"=>["Ransomware label match","A seed matches a verified ransomware reference.","Sources can be stale or mistaken.",80]
  }.freeze
  WEIGHTS = {"proximity"=>6,"value"=>6,"retention"=>3,"osint"=>6,"recency"=>3,"confidence"=>4,"service"=>7}
  def self.config(c,params={})
    settings = c.organization.settings
    enabled = RULES.keys - Array(settings["disabled"])
    defaults = {"hops"=>ENV.fetch("DEFAULT_TRACE_MAX_HOPS",6).to_i,"minimum"=>ENV.fetch("DEFAULT_MIN_VALUE_SATS",10000).to_i,"retain"=>0,"limit"=>100,"change"=>true,"exclude_mixing"=>true,"stop"=>[],"boundary"=>"","from"=>"","to"=>"","seed"=>c.seeds.first}
    p = defaults.merge(params.slice(*defaults.keys))
    {"hops"=>1..25,"minimum"=>0..Bitcoin::MAX,"retain"=>0..100,"limit"=>1..1000}.each do |key,range|
      p[key]=Integer(p[key])
      raise ArgumentError,"Invalid #{key}" unless range.cover?(p[key])
    end
    %w[from to].each{|d| Date.iso8601(p[d]) if p[d].present?}
    raise ArgumentError,"Invalid date range" if p["from"].present? && p["to"].present? && p["from"]>p["to"]
    p["seed"]=Bitcoin.seed(p["seed"]) if p["seed"].present?
    p["boundary"]=Bitcoin.seed(p["boundary"]) if p["boundary"].present?
    p["stop"]=Array(p["stop"]) & %w[Exchange Mixer Service]
    version = settings["model"] || "R1"
    weights = settings.dig("models",version) || WEIGHTS
    p.merge("rules"=>(enabled & Array(params["rules"]||enabled)).index_with{"1.0"},"model"=>version,"weights"=>weights,"app"=>CryptoForensics::VERSION,"provider"=>c.provider,"provider_version"=>c.provider=="Demo" ? "Synthetic/1.2" : "Esplora/1","chain"=>"Bitcoin","flow_version"=>BitcoinFlow::VERSION)
  end
  def self.snapshot(c)
    {"txs"=>c.txs.order(:time,:id).map(&:payload),"seeds"=>c.seeds,"labels"=>c.labels.order(:id).as_json,"osint"=>Observation.where(case_id:c.id).order(:id).as_json,"collected"=>c.files.order(:id).pluck(:created_at).map(&:iso8601),"date"=>Date.current.iso8601}
  end
  def self.quality(c,snap)
    issues = {}
    rows = snap["txs"]
    issues["Partial history · bounded public provider collection"]=18 if %w[Mempool Blockstream].include?(c.provider)
    issues["Investigator-supplied subset"]=12 if c.provider=="Import"
    issues["No transactions collected"]=80 if rows.empty?
    issues["Unconfirmed transactions present"]=12 if rows.any?{|t|t["state"]!="Confirmed"}
    issues["External history starts outside this sample"]=4 if rows.any?
    issues["Missing address or script context"]=10 if rows.any?{|t|(t["inputs"]+t["outputs"]).any?{|io|!io["address"]}}
    issues["Conflicting verified labels · review required"]=10 if snap["labels"].select{|l|l["verified"]}.group_by{|l|l["address"]}.any?{|_,items|items.map{|l|[l["label"],l["category"]]}.uniq.size>1}
    issues["Labels older than one year"]=10 if snap["labels"].any?{|l| Date.parse(l["created_at"]) < Date.parse(snap["date"])-365}
    issues["Earlier collection failed · verify completeness"]=10 if c.runs.where(status:"Failed",kind:%w[Ingestion Expansion]).exists?
    issues["Alternate source used · check provenance"]=5 if snap.dig("collection","fallbacks").to_i>0
    [ [100-issues.values.sum,0].max,issues.keys ]
  end
  def self.level(score) = score>=85 ? "Critical" : score>=65 ? "High" : score>=35 ? "Medium" : "Low"
  def self.change(t,seen)
    pair = t["outputs"].sort_by{|o|o["value"]}
    return unless pair.size==2 && pair.first["value"]*2<pair.last["value"]
    small = pair.first
    small if small["address"] && !seen.include?(small["address"]) && small["script"] && t["inputs"].any?{|i|i["script"]==small["script"]}
  end
  def self.mix?(t) = t["inputs"].size>=3 && t["outputs"].map{|o|o["value"]}.tally.values.max.to_i>=3
  def self.call(run)
    s = run.snapshot
    p = run.config
    seen = Set.new
    grouped = s["labels"].select{|l|l["verified"]}.group_by{|l|l["address"]}
    labels=grouped.filter_map{|address,items|[address,items.last] if items.map{|l|[l["label"],l["category"]]}.uniq.one?}.to_h
    rows = s["txs"]
    findings = []
    clusters = []
    case_wide = run.kind=="Ingestion" || p["all_collected"]
    scoped = (case_wide || !p["seed"]) ? s["seeds"] : [p["seed"]]
    lookup = rows.index_by{|t|t["txid"]}
    flow = BitcoinFlow.new(rows)
    distance = flow.distances(scoped)
    rows.each do |t|
      id = t["txid"]
      inputs,outputs = t.values_at("inputs","outputs")
      addrs = inputs.filter_map{|i|i["address"]}.uniq
      prev = inputs.filter_map do |input|
        lookup[input["prev"]] if flow.spender([input["prev"],input["vout"]]) == id
      end
      hop = distance[id]
      change = change(t,seen)
      seen.merge(Bitcoin.members(t))
      next if p["from"].present? && t["time"].to_s.first(10)<p["from"] || p["to"].present? && t["time"].to_s.first(10)>p["to"]
      next if !case_wide && scoped.any? && (hop.nil? || hop>p["hops"])
      # On an incoming payment, transaction-wide structure belongs to
      # the sender. Scope a selected recipient to its own outputs.
      receipt = !case_wide && hop == 0 && !scoped.include?(id) && !addrs.intersect?(scoped)
      outputs = outputs.select{|o|scoped.include?(o["address"])} if receipt
      transaction_total = t["outputs"].sum{|o|o["value"]}
      amount = outputs.sum{|o|o["value"]}
      next if amount<p["minimum"]
      services = outputs.filter_map{|o|labels[o["address"]]}.select{|l| %w[Service Mixer Exchange].include?(l["category"])}
      linked = receipt ? outputs.pluck("address") : Bitcoin.members(t)
      obs = s["osint"].select{|o|(linked+[id]).include?(o["subject"])}
      emit = lambda do |key,confidence,subject=nil|
        next unless p["rules"].key?(key)
        title,explanation,warning,base = RULES.fetch(key)
        signals = {"structure"=>base}
        {"proximity"=>hop && hop<=1,"value"=>amount>=100_000_000,"retention"=>outputs.any?{|o|o["value"]*100>=transaction_total*80},"osint"=>obs.any?,"recency"=>t["time"] && (Date.parse(s["date"])-Date.parse(t["time"])).between?(0,30),"confidence"=>obs.any?{|o|o.dig("info","confidence")=="High"},"service"=>services.any?{|l|l["category"]=="Mixer"}}.each{|k,on|signals[k]=p["weights"].fetch(k,0) if on}
        score = (signals.values.sum.clamp(0,100)*run.quality/100)
        info = {rule:key,version:"1.0",explanation:,warning:,score:,severity:level(score),signals:,quality:run.quality,confidence:confidence*run.quality/100,subject:,hop:,model:p["model"],amount:,time:t["time"],evidence:t["evidence_item_id"],related:prev.map{|r|r["txid"]},sources:obs.map{|o|o["id"]},labels:services.map{|l|l["id"]}}
        findings << {case_id:run.case_id,analysis_run_id:run.id,title:,status:"Requires review",subject:id,info:}
      end
      unless receipt
        mixing = mix?(t)
        emit.call("mixer",72) if mixing
        if addrs.size>1 && p["rules"]["multi"] && !(p["exclude_mixing"] && mixing)
          emit.call("multi",65)
          addrs.drop(1).each do |addr|
            clusters << {case_id:run.case_id,analysis_run_id:run.id,title:"Candidate cluster",status:"Unresolved",subject:id,info:{members:[addrs.first,addr],confidence:(mixing ? 20 : 65)*run.quality/100,rule:"multi",version:"1.0",warning:RULES["multi"][2],explanation:RULES["multi"][1],evidence:t["evidence_item_id"]}}
          end
        end
        emit.call("change",48,change["address"]) if change && p["change"]
        emit.call("fanin",76) if inputs.size>=3 && outputs.size==1
        emit.call("fanout",74) if outputs.size>=4
      end
      emit.call("high",92) if amount>=500_000_000
      emit.call("report",82) if (linked&s["seeds"]).any?{|a|labels.dig(a,"category")=="Ransomware"}
      emit.call("service",79,services.first["address"]) if services.any?
      emit.call("cashout",55) if services.any?{|l|l["category"]=="Exchange"}
      next if receipt
      deltas = prev.filter_map{|r|Time.parse(t["time"])-Time.parse(r["time"]) if t["time"] && r["time"]}
      emit.call("split",67) if outputs.size>1 && deltas.any?{|d| d.between?(0,3600)}
      emit.call("dormant",75) if deltas.any?{|d|d>=7.days.to_i}
      if outputs.size==2 && outputs.map{|o|o["value"]}.max*2>amount && inputs.any?{|i| r=lookup[i["prev"]]; r && prev.include?(r) && r["outputs"].size==2 && r["outputs"].max_by{|o|o["value"]}["index"]==i["vout"]}
        emit.call("peel",63)
      end
    end
    Finding.insert_all!(findings) if findings.any?
    ClusterEdge.insert_all!(clusters) if clusters.any?
  end
end
