class ChainAdapter
  def self.for(name)
    raise ArgumentError,"Not supported for this chain. Choose Bitcoin." unless name=="Bitcoin"
    BitcoinMainnet.new
  end
  class BitcoinMainnet
    def network = "Bitcoin"
    def unit = {name:"satoshi",per_coin:100_000_000}
    def address?(s) = Bitcoin.address?(s)
    def normalize(tx) = Bitcoin.normalize(tx)
    def relationships(tx) = Bitcoin.links(tx)
    def supported_rules = Analysis::RULES.keys
    def normalize_block(block)
      hash,height,time=block.values_at("id","height","timestamp")
      raise ArgumentError,"Invalid block" unless Bitcoin.txid?(hash) && height.is_a?(Integer) && height>=0 && time.is_a?(Integer)
      {hash:hash.downcase,height:,time:Time.at(time).utc}
    end
  end
end
