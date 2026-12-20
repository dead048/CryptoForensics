class Evaluation
  def self.validate(truth,ledger,seed)
    valid=truth.is_a?(Hash) && truth["version"].is_a?(String) && truth["version"].strip.length.between?(1,120) &&
      %w[clusters change transactions].all?{|key|truth[key].is_a?(Array)} &&
      truth["clusters"].all?{|pair|pair.is_a?(Array) && pair.size==2 && pair.uniq.size==2 && pair.all?{|s|Bitcoin.address?(s)}} &&
      truth["change"].all?{|s|Bitcoin.address?(s)} && truth["transactions"].all?{|s|Bitcoin.txid?(s)} &&
      ledger.is_a?(Array) && ledger.length.between?(1,500) && ledger.all?(Hash) && ledger.pluck("txid").uniq.size==ledger.size
    raise ArgumentError,"Check version, cluster pairs, change addresses, transaction IDs and ledger (1–500 unique transactions)." unless valid
    Bitcoin.seed(seed)
  end

  def self.confusion(expected,actual,n)
    tp=(expected & actual).size
    fp=(actual-expected).size
    fn=(expected-actual).size
    tn=[n-tp-fp-fn,0].max
    {tp:,fp:,fn:,tn:,precision:tp.fdiv([tp+fp,1].max),recall:tp.fdiv([tp+fn,1].max),false_positive_rate:fp.fdiv([tn+fp,1].max)}
  end

  def self.measure
    result=nil
    samples=10.times.map do
      start=Process.clock_gettime(Process::CLOCK_MONOTONIC)
      result=yield
      (Process.clock_gettime(Process::CLOCK_MONOTONIC)-start)*1000
    end.sort
    [result,{median_ms:((samples[4]+samples[5])/2).round(3),p95_ms:samples.last.round(3),samples:10}]
  end

  def self.predict(rows,threshold,disabled)
    seen=Set.new
    changes=[]
    pairs=[]
    rows.each do |t|
      inputs=t["inputs"].filter_map{|io|io["address"]}.uniq
      pairs.concat(inputs.take(1).product(inputs.drop(1))) if !disabled.include?("multi") && !Analysis.mix?(t) && threshold<=65
      change=Analysis.change(t,seen)
      changes<<change["address"] if change && threshold<=48 && !disabled.include?("change")
      seen.merge(Bitcoin.members(t))
    end
    [pairs.map(&:sort).uniq,changes.uniq,seen]
  end

  def self.run(user,params)
    threshold=Integer(params["threshold"]||50).clamp(0,100)
    provider=DemoProvider.new
    a=provider.addresses
    truth=params["dataset"].presence || {"version"=>"synthetic-1","clusters"=>[[a[3],a[31]],[a[3],a[32]],[a[40],a[41]],[a[40],a[42]],[a[40],a[43]]],"change"=>a[40,8],"transactions"=>provider.rows.map{|t|t["txid"]}}
    raise ArgumentError,"Expected a JSON object" unless truth.is_a?(Hash)
    imported=truth.key?("ledger")
    ledger=truth.fetch("ledger",provider.rows)
    seed=imported ? truth["seed"] : truth.fetch("seed",a[0])
    validate(truth,ledger,seed)
    seed=Bitcoin.seed(seed)
    disabled=(Array(user.organization.settings["disabled"]) | (Array(params["disable"]) & %w[multi change]))
    rows,ingestion=measure do
      ledger.map{|t|Bitcoin.normalize(t).as_json}.sort_by{|r|r["time"]||"~"}
    end
    predictions,analysis=measure{predict(rows,threshold,disabled)}
    predicted,changes,seen=predictions
    reachable=BitcoinFlow.new(rows).distances([seed]).keys
    raise ArgumentError,"The starting seed is absent from the ledger." if reachable.empty?
    pairs=truth["clusters"].map{|pair|pair.map{|v|Bitcoin.seed(v)}.sort}.uniq
    expected_change=truth["change"].map{|v|Bitcoin.seed(v)}.uniq
    universe=(seen.to_a | pairs.flatten | expected_change).length
    expected=truth["transactions"].map(&:downcase).uniq
    missing=expected-reachable
    rate=nil
    if truth.key?("provider_attempts") || truth.key?("provider_failures")
      calls=Integer(truth.fetch("provider_attempts"))
      failed=Integer(truth.fetch("provider_failures"))
      raise ArgumentError,"Invalid provider counts" unless calls>0 && failed.between?(0,calls)
      rate=failed.fdiv(calls)
    end
    result={threshold:,dataset:truth["version"],seed:,size:rows.size,ledger_hash:Integrity.hash(ledger),
      clusters:confusion(pairs,predicted,universe*(universe-1)/2),
      addresses:confusion(pairs.flatten.uniq,predicted.flatten.uniq,universe),
      change:confusion(expected_change,changes,universe),
      unexpected_pairs:predicted-pairs,missed_pairs:pairs-predicted,unexpected_change:changes-expected_change,missed_change:expected_change-changes,
      missing_transactions:missing,trace_coverage:expected.any? ? (expected.size-missing.size).fdiv(expected.size) : nil,
      unexplained_stop_rate:expected.any? ? missing.size.fdiv(expected.size) : nil,
      latency:{ingestion:,analysis:},provider_error_rate:rate,provider_rate_basis:rate.nil? ? "No provider observations" : "Supplied acquisition counts",
      incomplete_rate:rows.count{|r|r["state"]!="Confirmed"}.fdiv(rows.size),rule_version:"1.0",flow_version:BitcoinFlow::VERSION,
      disabled:,model:user.organization.settings["model"]||"R1",provider:imported ? "Imported ledger" : provider.version,app:CryptoForensics::VERSION}
    Experiment.create!(organization_id:user.organization_id,sha256:Integrity.hash(truth),dataset:truth,result:).as_json(except: :dataset)
  rescue NoMethodError,KeyError,TypeError
    raise ArgumentError,"Check the dataset fields and Esplora ledger format."
  end
end
