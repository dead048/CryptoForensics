class DemoProvider < BlockchainProviders::Base
  attr_reader :rows, :addresses
  def initialize(seed=Bitcoin.demo_address(0),date=Date.new(2026,5,12))
    @seed = seed
    @date = date
    original=seed==Bitcoin.demo_address(0)
    @addresses = Array.new(280){|i|Bitcoin.demo_address(original ? i : "#{seed}-#{i}")}
    @addresses[0] = seed unless Bitcoin.txid?(seed)
    @rows = []
    @pool = Hash.new{|h,k|h[k]=[]}
    generate
  end
  def version = "Synthetic/1.2"
  def health_check = {available:true,message:"#{rows.length} synthetic transactions"}
  def transaction(id) = rows.find{|r|r["txid"]==id}
  def address(a,page:1,per_page:25) = rows.select{|r|(r["vin"].map{|i|i["prevout"]}+r["vout"]).any?{|o|o["scriptpubkey_address"]==a}}.slice((page-1)*per_page,per_page)
  def block(id) = rows.filter_map{|r|r["status"] if r["status"]["block_hash"]==id}.first
  def output(i,v) = {"scriptpubkey_address"=>addresses.fetch(i),"value"=>v,"scriptpubkey_type"=>"v0_p2wpkh"}
  def send_tx(from,to,mins,multi:false)
    id = Integrity.hash("#{@seed}/#{@date}/#{rows.length}")
    id = @seed if rows.empty? && Bitcoin.txid?(@seed)
    inputs = from.flat_map do |i|
      if @pool[i].empty?
        [{"txid"=>Integrity.hash("#{id} prev #{i}"),"vout"=>0,"prevout"=>output(i,1_000_000)}]
      else
        @pool[i].shift(multi ? @pool[i].size : 1)
      end
    end
    total = inputs.sum{|i|i["prevout"]["value"]}
    if rows.empty?
      inputs.first["prevout"]["value"] = total = 1_285_001_000
    end
    left = total-1000
    outs = to.map.with_index do |(i,value),idx|
      o = output(i,value || left)
      left -= o["value"]
      @pool[i] << {"txid"=>id,"vout"=>idx,"prevout"=>o}
      o
    end
    height = 926000 + mins.div(10)
    @rows << {"txid"=>id,"vin"=>inputs,"vout"=>outs,"fee"=>1000,"size"=>100+inputs.size*68+outs.size*31,
      "status"=>{"confirmed"=>true,"block_height"=>height,"block_hash"=>Integrity.hash("fictional #{height}"),"block_time"=>@date.to_time.utc.to_i+3600+mins*60}}
  end
  def generate
    send_tx([270],{0=>nil},0)
    send_tx([0],{1=>825_000_000,2=>nil},10)
    send_tx([1],{3=>620_000_000,4=>nil},20)
    send_tx([2],{4=>160_000_000,5=>nil},30)
    send_tx([3,31,32],{6=>nil},60)
    send_tx([4],{7=>nil},70,multi:true)
    send_tx([5,33],{8=>nil},80)
    send_tx([6],{9=>nil},100)
    send_tx([7,34,35],{10=>110_000_000,11=>110_000_000,12=>110_000_000,13=>nil},120)
    send_tx([8],{12=>nil},140)
    last = 11
    8.times do |i|
      send_tx([last],{40+i=>3_000_000,50+i=>nil},180+i*180)
      last = 50+i
    end
    send_tx([40,41,42,43],{60=>nil},1900)
    send_tx([12],{61=>nil},3200,multi:true)
    send_tx([13],{62=>500_000,63=>500_000,64=>500_000,65=>nil},6400)
    send_tx([10],{66=>nil},11300)
    send_tx([61],{67=>nil},12800)
    send_tx([67],{68=>nil},16000)
    send_tx([68],{69=>nil},19700)
    send_tx([69],{70=>nil},22600)
    send_tx([70],{71=>nil},24100)
    send_tx([71],{72=>nil},28300)
    send_tx([72],{73=>nil},30100)
    send_tx([73],{74=>nil},33400)
    send_tx([74],{75=>nil},36000)
    send_tx([75],{76=>nil},37300)
    # A service batch funds twenty subsequent branches of the same ledger.
    send_tx([9],(80..99).to_h{|k|[k,k==99 ? nil : 30_000_000]},2100)
    [2350,3490,7110,7470,8600,11300,15700,16810,16970,17320,21300,24500,24980,27600,31400,32300,35760,36110,36550,37700].each_with_index do |minute,i|
      send_tx([80+i],{100+i=>nil},minute)
      if [1,3,6,8,9,11,14,16,17,19].include?(i)
        send_tx([100+i,160+i,180+i],{120+i=>8_000_000,140+i=>8_000_000,200+i=>8_000_000,220+i=>nil},minute+20)
      elsif i%3!=0
        send_tx([100+i],{120+i=>420000,140+i=>nil},minute+20)
      end
    end
  end
end
