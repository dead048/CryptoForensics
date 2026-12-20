class Traversal
  def self.hop(run)
    p,s,cp = run.config,run.snapshot,run.checkpoint
    txs = s["txs"].index_by{|t|t["txid"]}
    flow = BitcoinFlow.new(s["txs"])
    changes = Set.new
    history = Set.new
    txs.each_value do |t|
      o=Analysis.change(t,history)
      changes << [t["txid"],o["index"]] if o
      history.merge(Bitcoin.members(t))
    end
    seed = p["seed"]
    initial = txs.values.select{|t| t["txid"]==seed || t["inputs"].any?{|i|i["address"]==seed}}
    receipt_only = initial.empty?
    initial = txs.values.select{|t|t["outputs"].any?{|o|o["address"]==seed}} if receipt_only
    frontier = cp["next"] || initial.map{|t|[t["txid"],seed]}
    raise ArgumentError,"No collected transactions for this seed. Add the address to Intake first." if frontier.empty?
    seen = Set.new(cp["seen"])
    following = []
    paths = []
    labels = s["labels"].select{|l|l["verified"]}.group_by{|l|l["address"]}
    hop = run.hop+1
    frontier.each_with_index do |(id,parent),idx|
      t=txs.fetch(id)
      next unless seen.add?(id)
      total=t["outputs"].sum{|o|o["value"]}
      t["outputs"].each do |o|
        address = o["address"]
        next if hop == 1 && receipt_only && address != seed
        pair = [id,o["index"]]
        child = flow.spender(pair)
        fraction = total>0 ? o["value"]*100/total : 0
        reason = if idx>=p["limit"] then "Hop transaction limit"
          elsif o["value"]<p["minimum"] then "Below minimum"
          elsif fraction<p["retain"] then "Below retention"
          elsif p["from"].present? && t["time"].to_s.first(10)<p["from"] || p["to"].present? && t["time"].to_s.first(10)>p["to"] then "Outside dates"
          elsif address==p["boundary"] then "Manual boundary"
          elsif Array(labels[address]).any?{|label|p["stop"].include?(label["category"])} then "Service boundary"
          elsif !p["change"] && changes.include?(pair) then "Candidate change"
          elsif flow.conflict?(pair) then "Conflicting spend evidence"
          elsif !child && !address then "No matching script spend in snapshot"
          elsif !child then "No spend in snapshot"
          elsif seen.include?(child) then "Already visited"
          elsif hop>=p["hops"] then "Hop limit"
          else
            following << [child,id]
            "Continues"
          end
        paths << {analysis_run_id:run.id,hop:,parent:,txid:id,output_index:o["index"],spending_txid:child,address:,value:o["value"],retained:fraction,time:t["time"],reason:}
      end
    end
    following.reject!{|child,_|seen.include?(child)}
    TracePath.insert_all!(paths) if paths.any?
    run.update!(hop:,checkpoint:{next:following,seen:seen.to_a})
    following.empty?
  end
end
