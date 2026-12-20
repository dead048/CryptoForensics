# Compare exact addresses locally. Never send a case, address, name or search
# term to the list publisher. Save only matching source extracts in the case.
class AddressScreen
  URL="https://sanctionslistservice.ofac.treas.gov/api/PublicationPreview/exports/SDN.CSV"
  COMMENTS=URL.sub("SDN.CSV","SDN_COMMENTS.CSV")
  DEMO="https://example.org/fictional/public-bulletin"
  def self.parse_sdn(bytes,comments=nil)
    rows=[]
    invalid=0
    parties={}
    extras={}
    if comments
      CSV.parse(comments.dup.force_encoding("UTF-8").delete_suffix("\x1a")) do |item|
        id=item[0].to_s.strip
        raise ArgumentError,"Unexpected supplemental comments format" unless item.size==2 && id.match?(/\A\d+\z/)
        (extras[id]||=[])<<item[1].to_s
      end
      raise ArgumentError,"Empty supplemental file" if extras.empty?
    end
    CSV.parse(bytes.dup.force_encoding("UTF-8")) do |item|
      next unless item.size>=12
      id=item[0].to_s.strip
      next unless id.match?(/\A\d+\z/)
      entity=item[2].to_s.strip=="-0-" ? item[1].to_s.strip.first(120) : "Listed party"
      parties[id]=entity
      [item[11].to_s,*Array(extras[id])].each_with_index do |remarks,index|
        remarks.scan(/Digital Currency Address - XBT\s+([a-zA-Z0-9]+)/i).flatten.each do |address|
          unless Bitcoin.address?(address)
            invalid+=1
            next
          end
          rows<<{"address"=>Bitcoin.seed(address),"entity"=>entity,"reference"=>"SDN entry #{id}","url"=>index.zero? ? URL : COMMENTS}
        end
      end
    end
    raise ArgumentError,"Mismatched SDN publications. Retry later." if (extras.keys-parties.keys).any?
    raise ArgumentError,"Source format changed. Screening unavailable." if rows.empty?
    digests={URL=>Integrity.hash(bytes)}
    digests[COMMENTS]=Integrity.hash(comments) if comments
    {"rows"=>rows.uniq{|row|row.values_at("reference","address")},"skipped"=>invalid,
      "hash"=>comments ? Integrity.hash(digests) : digests[URL],"source_hashes"=>digests,"retrieved"=>Time.current.iso8601}
  rescue CSV::MalformedCSVError,EncodingError
    raise ArgumentError,"Could not validate the public source."
  end

  def self.public_list
    cache=CryptoForensics::CACHE
    key="cf:sdn:xbt:2"
    saved=cache.get(key)
    return JSON.parse(saved) if saved
    main,path=fetch_source(URL)
    comments,extra_path=fetch_source(COMMENTS)
    raise ArgumentError,"Different publication versions. Retry later." if File.dirname(path)!=File.dirname(extra_path)
    list=parse_sdn(main,comments).merge("publication"=>path,"supplement"=>extra_path)
    cache.set(key,list.to_json,ex:3600)
    list
  rescue IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError
    raise ArgumentError,"Source unavailable. Retry later or use an authorized CSV."
  end

  def self.fetch_source(url)
    uri=URI(url)
    filename=File.basename(uri.path)
    bytes="".b
    2.times do |index|
      redirect=nil
      Net::HTTP.start(uri.host,443,use_ssl:true,open_timeout:6,read_timeout:25) do |http|
        http.request(Net::HTTP::Get.new(uri)) do |res|
          if res.is_a?(Net::HTTPRedirection) && index.zero?
            target=URI.parse(res["location"].to_s)
            allowed=target.is_a?(URI::HTTPS) && target.port==443 && !target.userinfo &&
              target.host=="wc2h-sls-prod-public-published.s3.us-gov-west-1.amazonaws.com" &&
              target.path.start_with?("/Published/") && target.path.end_with?("/#{filename}")
            raise ArgumentError,"Unexpected source location" unless allowed
            redirect=target
            next
          end
          raise ArgumentError,"Source unavailable. HTTP #{res.code}" unless res.is_a?(Net::HTTPSuccess)
          res.read_body do |chunk|
            raise ArgumentError,"Source exceeds 20 MiB" if bytes.bytesize+chunk.bytesize>20.megabytes
            bytes<<chunk
          end
        end
      end
      break unless redirect
      uri=redirect
    end
    [bytes,uri.path]
  end

  def self.local_list(c,body)
    case body["source"]
    when "OFAC"
      return public_list
    when "Fixture"
      raise ArgumentError,"Only available in demo cases" unless c.provider=="Demo"
      rows=[{"address"=>c.seeds.find{|s|Bitcoin.address?(s)} || c.addresses.order(:id).first&.address,
             "entity"=>"Orchard Training Service","reference"=>"Training bulletin 07","url"=>DEMO}]
      raw=rows.to_json
    when "CSV"
      _,raw=Collection.file(body)
      table=CSV.parse(raw,headers:true)
      raise ArgumentError,"Use 1–5,000 rows with address, entity, reference and url" unless table.size.between?(1,5000) && table.headers.size==4 && table.headers.compact.sort==%w[address entity reference url]
      rows=table.map do |row|
        addr=Bitcoin.seed(row["address"])
        url=URI.parse(row["url"].to_s)
        raise ArgumentError,"Each row needs a Bitcoin address, entity, reference and HTTPS URL" unless Bitcoin.address?(addr) && url.is_a?(URI::HTTPS) && url.host.present? && !url.userinfo && row["url"].size<=2048 && %w[entity reference].all?{|k|row[k].to_s.strip.length.between?(1,160)}
        row.to_h.merge("address"=>addr)
      end
    else raise ArgumentError,"Choose a screening source"
    end
    {"rows"=>rows.uniq,"skipped"=>0,"hash"=>Integrity.hash(raw),"retrieved"=>Time.current.iso8601}
  rescue CSV::MalformedCSVError,URI::InvalidURIError
    raise ArgumentError,"Check the CSV format and HTTPS references."
  end

  def self.apply(c,user,body)
    source=body.fetch("source")
    list=local_list(c,body)
    c.with_lock do
      raise ArgumentError,"This case is read only" unless c.active? && user.reload.permits?(c,:edit)
      addresses=c.addresses.pluck(:address).to_set
      raise ArgumentError,"Collect address records first" if addresses.empty?
      matches=list["rows"].select{|row|addresses.include?(row["address"])}
      raise ArgumentError,"Over 500 matches. Split this file into smaller lists." if matches.size>500
      result=list.except("rows").merge("source"=>source,"checked"=>addresses.size,"indicators"=>list["rows"].size,"matches"=>matches,"url"=>source=="OFAC" ? URL : nil)
      evidence=Integrity.capture(c,user,"screen-#{source}.json",source,"Address screening",result.to_json,result.except("matches"))
      added=0
      previous=Observation.where(case_id:c.id).pluck(:info).filter_map{|i|i["match_id"]}.to_set
      matches.each do |row|
        key=Integrity.hash([source,row])
        next unless previous.add?(key)
        title="#{source} address match · #{row['entity']}"
        info={"subject"=>row["address"],"title"=>title,"type"=>"Address screening","url"=>row["url"],
          "entity"=>row["entity"],"match_id"=>key,"accessed"=>Date.current.iso8601,"confidence"=>"Medium",
          "quote"=>"#{row['reference']} · #{row['address']}","notes"=>"Exact reference match. Independently verify control, context and current listing.",
          "evidence"=>evidence.id,"source_hash"=>list["hash"]}
        Observation.create!(case_id:c.id,user_id:user.id,title:,subject:row["address"],info:,status:"Requires review",sha256:Integrity.hash(info))
        added+=1
      end
      summary=result.except("matches").merge("added"=>added,"matches"=>matches.length,"evidence"=>evidence.id)
      AuditLog.record(user,c,"Address screening",evidence.id,summary)
      c.touch
      summary
    end
  end
end
