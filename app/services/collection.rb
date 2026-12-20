class Collection
  def self.file(data)
    name = data.fetch("name").to_s
    raise ArgumentError,"Use a plain .txt, .csv or .json file name" unless name.match?(/\A[\w ()-]{1,96}\.(txt|csv|json)\z/i)
    content = data.fetch("content").to_s
    raise ArgumentError,"Only plain text evidence up to 2 MiB is supported" unless content.bytesize.between?(1,2.megabytes) && content.valid_encoding? && !content.match?(/[\x00-\x08\x0b-\x1f]|<\s*(script|svg|iframe|html|object|embed)\b/i)
    [name,content]
  end
  def self.preview(data)
    name,bytes = file(data)
    if name.downcase.end_with?(".csv")
      items = CSV.parse(bytes,headers:true).map{|row| Bitcoin.seed(row["seed"])}
      raise ArgumentError,"CSV requires 1–50 entries under a seed header" unless items.length.between?(1,50)
      {seeds:items.uniq,transactions:[]}
    else
      rows = JSON.parse(bytes)
      raise ArgumentError,"Expected a JSON array of 1–500 Esplora transactions" unless rows.is_a?(Array) && rows.length.between?(1,500) && rows.all?(Hash)
      {seeds:[],transactions:rows.map{|r| Bitcoin.normalize(r)}}
    end
  rescue JSON::ParserError, CSV::MalformedCSVError, KeyError, TypeError, NoMethodError
    raise ArgumentError,"Invalid import. Check the schema in the intake guide."
  end
  def self.persist(c,user,rows,raw,name,metadata={})
    adapter=ChainAdapter.for("Bitcoin")
    pairs = rows.map{|t| [adapter.normalize(t),t]}
    c.with_lock do
      raise ArgumentError,"Case is locked" unless c.active?
      file = Integrity.capture(c,user,name,metadata.fetch(:provider,c.provider),"Provider response",raw,metadata.merge(normalizer:"BTC/1.0"))
      existing=c.txs.where(txid:pairs.map{|n,_|n[:txid]}).pluck(:txid,:normalized_hash).to_h
      incoming=[]
      pairs.each do |norm,_|
        digest = Integrity.hash(norm)
        old = existing[norm[:txid]]
        if old
          raise ArgumentError,"Conflicting transaction snapshot. Create a separate case." unless old==digest
          next
        end
        existing[norm[:txid]]=digest
        incoming << norm.merge(case_id:c.id,evidence_item_id:file.id,normalized_hash:digest)
      end
      if incoming.any?
        raise ArgumentError,"Case collection limit reached (2,000 transactions)" if c.txs.count+incoming.size>2000
        LedgerTx.insert_all!(incoming)
        refresh(c)
      end
      file
    end
  end
  def self.refresh(c)
    rows = {}
    c.txs.order(:time,:id).each do |t|
      seen = Set.new
      [t.inputs,t.outputs].each_with_index do |list,i|
        list.each do |o|
          addr = o["address"]
          next unless addr
          r = rows[addr] ||= {case_id:c.id,address:addr,first_seen:t.time,last_seen:t.time,script:o["script"],received:0,sent:0,count:0}
          r[:count]+=1 if seen.add?(addr)
          r[:last_seen] = t.time if t.time
          r[i.zero? ? :sent : :received]+=o["value"]
        end
      end
    end
    Address.upsert_all(rows.values,unique_by:[:case_id,:address]) if rows.any?
    c.touch
  end
  def self.ingest(c,user,seeds)
    return if c.provider=="Import"
    raise ArgumentError,"Provider disabled by administrator" unless c.organization.settings.fetch("providers",%w[Demo Import Mempool Blockstream]).include?(c.provider)
    if c.provider=="Demo"
      seeds.each do |s|
        next if c.txs.exists?(txid:s) || c.addresses.exists?(address:s)
        demo = DemoProvider.new(s,c.incident)
        persist(c,user,demo.rows,demo.rows.to_json,"Synthetic ledger #{s.first(8)}.json",{version:demo.version})
      end
    else
      provider = BlockchainProviders::PublicProvider.new(c.provider)
      seeds.each do |s|
        data,raw,time,path = Bitcoin.txid?(s) ? provider.transaction(s) : provider.address(s)
        rows = data.is_a?(Hash) ? [data] : data
        raise BlockchainProviders::Failure,"Unexpected response from provider" unless rows.is_a?(Array) && rows.all?{|t| t.is_a?(Hash) && (Bitcoin.txid?(s) ? t["txid"]==s : Bitcoin.members(Bitcoin.normalize(t).deep_stringify_keys).include?(s))}
        persist(c,user,rows,raw,"Bitcoin #{s.first(8)}.json",{retrieved:time,path:,version:provider.version})
      end
    end
  end
end
