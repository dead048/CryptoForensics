# A unit of work consists of one provider response and its cursor. Save the
# response and the next cursor together, without holding row locks over HTTP.
class HistoryCollector
  PROVIDERS=%w[Mempool Blockstream].freeze
  def self.start(c,user,params)
    raise ArgumentError,"Use a public Bitcoin case for collection" unless PROVIDERS.include?(c.provider)
    seed=Bitcoin.seed(params["seed"])
    raise ArgumentError,"Add this seed in Intake first" unless c.seeds.include?(seed)
    raise ArgumentError,"Another collection is open" if c.runs.where(kind:%w[Expansion Ingestion],status:%w[Queued Running Paused]).exists?
    available=c.organization.settings.fetch("providers",PROVIDERS)
    raise ArgumentError,"Primary provider is disabled" unless available.include?(c.provider)
    options=Analysis.config(c,params.slice("seed","minimum","hops"))
    batch=Integer(params.fetch("batch",50))
    raise ArgumentError,"Use 1–250 requests per batch" unless batch.between?(1,250)
    fallback=(PROVIDERS-[c.provider]).first if params["fallback"]==true
    raise ArgumentError,"Alternate provider is disabled" if fallback && !available.include?(fallback)
    options.merge!("batch"=>batch,"fallback"=>fallback,"history"=>params["history"]==true,"follow"=>params["follow"]==true)
    input={"seeds"=>[seed]}
    initial=[Bitcoin.txid?(seed) ? "tx" : "page",seed,0]
    cp={"queue"=>[initial],"read"=>[],"seen"=>[],"fetched"=>0,"sources"=>{},"errors"=>0,"pages"=>0,"fallbacks"=>0,"before"=>c.txs.count}
    run=c.runs.create!(kind:"Expansion",user:,status:"Queued",config:options,snapshot:input,sha256:Integrity.hash(input),checkpoint:cp)
    AuditLog.record(user,c,"History collection queued",run.id,options)
    run
  end

  def initialize(run)
    @run=run
    @case=run.dossier
    @config=run.config
    @seed=@config.fetch("seed")
    @cp=run.checkpoint.deep_dup
    @queue=@cp.fetch("queue")
    @task=@queue.first
    @kind,@id,@depth,@cursor=@task
  end

  def request(provider)
    source=BlockchainProviders::PublicProvider.new(provider)
    case @kind
    when "page" then @cursor ? source.older(@id,@cursor) : source.address(@id)
    when "tx" then source.transaction(@id)
    when "outputs" then source.outspends(@id)
    else raise ArgumentError,"Unknown collection step"
    end
  end

  def fetch
    @provider=@config["provider"]
    enabled=@case.organization.settings.fetch("providers",PROVIDERS)
    raise ArgumentError,"Provider disabled by administrator" unless enabled.include?(@provider)
    begin
      request(@provider)
    rescue BlockchainProviders::Throttled
      raise
    rescue BlockchainProviders::Failure => e
      replacement=@config["fallback"]
      raise unless replacement && enabled.include?(replacement)
      @failure=e.message
      @cp["errors"]+=1
      @cp["fallbacks"]+=1
      @provider=replacement
      request(replacement)
    end
  end

  def schedule_outputs(tx,depth)
    return unless @config["follow"] && depth<@config["hops"]
    id=tx["txid"]
    return if @cp["seen"].include?(id)
    @cp["seen"]<<id
    @queue<<["outputs",id,depth]
  end

  def page(data)
    raise ArgumentError,"Invalid address page" unless data.is_a?(Array) && data.all?(Hash)
    rows=data.map{|item|Bitcoin.normalize(item).deep_stringify_keys}
    raise ArgumentError,"History contains unrelated transactions" unless rows.all?{|t|Bitcoin.members(t).include?(@seed)}
    confirmed=rows.select{|t|t["state"]=="Confirmed"}
    @cp["pages"]+=1
    if confirmed.size>=25
      cursor=confirmed.last["txid"]
      raise ArgumentError,"Provider repeated a page cursor" if @cp["read"].include?(cursor)
      @cp["read"]<<cursor
      @queue.unshift(["page",@seed,0,cursor]) if @config["history"]
    else
      @cp["history_end"]=true
    end
    rows.each{|t|schedule_outputs(t,0) if t["inputs"].any?{|i|i["address"]==@seed}}
    data
  end

  def transaction(data)
    raise ArgumentError,"Wrong transaction returned" unless data.is_a?(Hash) && data["txid"]==@id
    child=Bitcoin.normalize(data).deep_stringify_keys
    if @cursor
      parent,index=@cursor
      output=@case.txs.find_by!(txid:parent).outputs.fetch(index)
      match=child["inputs"].any?{|i|i["prev"]==parent && i["vout"]==index && BitcoinFlow.matches?(output,i)}
      raise ArgumentError,"Spend reference conflicts with recorded output" unless match
    end
    schedule_outputs(child,@depth)
    [data]
  end

  def outspends(data)
    tx=@case.txs.find_by!(txid:@id)
    raise ArgumentError,"Incomplete output status list" unless data.is_a?(Array) && data.length==tx.outputs.length
    data.each_with_index do |spend,index|
      raise ArgumentError,"Invalid output status" unless spend.is_a?(Hash) && [true,false].include?(spend["spent"])
      next unless spend["spent"] && tx.outputs[index]["value"]>=@config["minimum"]
      id=spend["txid"]
      raise ArgumentError,"Invalid follow-up transaction" unless Bitcoin.txid?(id)
      next if @cp["seen"].include?(id) || @queue.any?{|k,i| k=="tx" && i==id}
      @queue<<["tx",id,@depth+1,[@id,index]]
      raise ArgumentError,"Too many branches. Narrow the output minimum." if @queue.size>4000
    end
    []
  end

  def step
    return :finished if @task.nil?
    data,raw,at,path=fetch
    @queue.shift
    rows=case @kind
      when "tx" then transaction(data)
      when "page" then page(data)
      when "outputs" then outspends(data)
    end
    @case.with_lock do
      @run.reload
      return :halt unless @case.active? && @run.status=="Running" && @run.checkpoint["queue"].first==@task
      raise ArgumentError,"Requester no longer authorized" unless @run.user.reload.permits?(@case,:edit)
      meta={retrieved:at,path:,provider:@provider,version:"Esplora/1",run:@run.id,depth:@depth,primary_error:@failure}.compact
      file=Collection.persist(@case,@run.user,rows,raw,"#{@kind}-#{@id.first(10)}.json",meta)
      AuditLog.record(@run.user,@case,"Alternate provider used",file.id,meta) if @failure
      @cp["sources"][@provider]=@cp["sources"].fetch(@provider,0)+1
      @cp["fetched"]+=1
      @cp["added"]=@case.txs.count-@cp["before"]
      paused=@queue.any? && (@cp["fetched"]%@config["batch"]).zero?
      @run.update!(checkpoint:@cp,hop:[@run.hop,@depth].max,status:paused ? "Paused" : "Running",
                   error:paused ? "Batch complete. Resume to collect the next batch." : nil)
      return :halt if paused
    end
    @queue.empty? ? :finished : :more
  end
end
