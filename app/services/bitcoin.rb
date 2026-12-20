class Bitcoin
  BASE58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
  BECH = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
  GENERATORS = [0x3b6a57b2,0x26508e6d,0x1ea119fa,0x3d4233dd,0x2a1462b3]
  MAX = 2_100_000_000_000_000
  def self.checksum(words)
    [3,3,0,2,3,*words].reduce(1) do |sum,v|
      high = sum >> 25
      next_sum = ((sum & 0x1ffffff)<<5)^v
      GENERATORS.each_with_index { |g,i| next_sum ^= g if high[i]==1 }
      next_sum
    end
  end
  def self.demo_address(id)
    digits = [0,*Digest::SHA256.digest("Forensics sample #{id}").bytes.first(20).pack("C*").unpack1("B*").scan(/.{5}/).map{|s|s.to_i(2)}]
    sum = checksum(digits+[0]*6)^1
    "bc1"+(digits+6.times.map{|i|(sum>>(25-5*i))&31}).map{|d| BECH[d]}.join
  end
  def self.txid?(s) = s.is_a?(String) && s.match?(/\A[0-9a-fA-F]{64}\z/)
  def self.address?(s)
    return false unless s.is_a?(String) && s.length.between?(14,74)
    if s.downcase.start_with?("bc1")
      return false unless s.downcase==s || s.upcase==s
      words = s[3..].downcase.chars.map{|ch| BECH.index(ch)}
      return false if words.include?(nil) || words.first>16
      bits = words[1...-6].map{|w| "%05b"%w}.join
      size = bits.length/8
      return false unless size.between?(2,40) && bits.length%8<5 && bits[size*8..].to_i(2).zero?
      return words.first.zero? ? [20,32].include?(size) && checksum(words)==1 : checksum(words)==0x2bc830a3
    end
    return false unless s.match?(/\A[13][1-9A-HJ-NP-Za-km-z]{25,34}\z/)
    num = s.chars.reduce(0){|v,ch| v*58+BASE58.index(ch)}
    body = "\0".b*s[/\A1*/].size+[num.to_s(16).rjust(((num.bit_length+7)/8)*2,"0")].pack("H*")
    body.size==25 && [0,5].include?(body.getbyte(0)) && Digest::SHA256.digest(Digest::SHA256.digest(body[0,21]))[0,4]==body[-4,4]
  end
  def self.seed(s)
    s = s.to_s.strip
    raise ArgumentError,"Enter a valid Bitcoin mainnet address or 64-character transaction ID. Other chains are not supported." unless txid?(s) || address?(s)
    txid?(s) || s.downcase.start_with?("bc1") ? s.downcase : s
  end
  def self.btc(sats) = format("%d.%08d",sats.abs/100_000_000,sats.abs%100_000_000).prepend(sats<0 ? "-" : "")
  def self.amount(n)
    raise ArgumentError,"Values must be integer satoshis" unless n.is_a?(Integer) && n.between?(0,MAX)
    n
  end
  def self.normalize(t)
    raise ArgumentError,"Invalid transaction ID" unless txid?(t["txid"])
    status = t.fetch("status")
    raise ArgumentError,"Missing confirmation state" unless [true,false].include?(status["confirmed"])
    if status["confirmed"]
      raise ArgumentError,"Missing block metadata" unless txid?(status["block_hash"]) && status["block_height"].is_a?(Integer) && status["block_time"].is_a?(Integer)
    end
    transform = ->(io,i) {
      addr = io["scriptpubkey_address"]
      raise ArgumentError,"Invalid Bitcoin address in transaction" if addr && !address?(addr)
      {index:i,address:addr && seed(addr),value:amount(io["value"]),script:io["scriptpubkey_type"],hex:io["scriptpubkey"]}
    }
    inputs = t.fetch("vin").each_with_index.map do |v,i|
      next {index:i,coinbase:true,value:0} if v["is_coinbase"]
      raise ArgumentError,"Invalid previous output" unless txid?(v["txid"]) && v["vout"].is_a?(Integer) && v["vout"]>=0
      transform.call(v.fetch("prevout"),i).merge(prev:v["txid"].downcase,vout:v["vout"])
    end
    outputs = t.fetch("vout").each_with_index.map {|o,i| transform.call(o,i)}
    raise ArgumentError,"Empty transaction" if inputs.empty? || outputs.empty?
    fee = t["fee"] && amount(t["fee"])
    total_in = inputs.sum{|v|v[:value]}
    total_out = outputs.sum{|v|v[:value]}
    raise ArgumentError,"Invalid payment totals" if total_out>MAX || (!inputs.first[:coinbase] && (total_out>total_in || (fee && total_in-total_out!=fee)))
    {txid:t["txid"].downcase,inputs:,outputs:,block_hash:status["block_hash"],height:status["block_height"],time:status["confirmed"] ? Time.at(status["block_time"]).utc : nil,bytes:t["size"],fee_sats:fee,state:status["confirmed"] ? "Confirmed" : "Unconfirmed"}
  end
  def self.members(t) = (t["inputs"]+t["outputs"]).filter_map{|i|i["address"]}.uniq
  def self.links(t) = t["inputs"].filter_map{|i|i["address"]}.uniq.product(t["outputs"].select{|o|o["address"]})
end
