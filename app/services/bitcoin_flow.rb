# A previous transaction ID identifies a payment, but only (txid, vout)
# identifies which recipient's output was spent. Build the complete index
# before walking it so that same-block transaction order does not matter.
class BitcoinFlow
  VERSION = "1.2"

  def self.matches?(output,input)
    return false unless output["address"]==input["address"] && output["value"]==input["value"]
    left,right=output["hex"],input["hex"]
    if left.present? && right.present?
      left.is_a?(String) && right.is_a?(String) && left.match?(/\A(?:[a-fA-F0-9]{2})+\z/) && left.casecmp?(right)
    else
      output["address"].present?
    end
  end

  # Scripts without a decoded address are shown by outpoint only.
  def script_links
    @spends.filter_map do |key,child|
      next if conflict?(key)
      id,index=key
      output=@transactions.fetch(id)["outputs"].fetch(index)
      next if output["address"]
      {a:id,b:child,tx:child,value:output["value"],index:,time:@transactions.fetch(child)["time"]}
    end
  end

  def initialize(rows)
    @transactions = rows.index_by { |t| t.fetch("txid") }
    @spends = {}
    @conflicts = Set.new
    rows.each do |tx|
      tx.fetch("inputs").each do |input|
        next if input["coinbase"]
        parent = @transactions[input["prev"]]
        next unless parent
        output = parent["outputs"][input.fetch("vout")]
        next unless output
        key = [parent["txid"], input["vout"]]
        if @spends.key?(key) || !self.class.matches?(output,input)
          @conflicts.add(key)
        else
          @spends[key] = tx["txid"]
        end
      end
    end
  end

  def conflict?(key) = @conflicts.include?(key)
  def spender(key) = conflict?(key) ? nil : @spends[key]

  # Direct receipts give context, not control of other outputs. Only a
  # transaction seed or an actual spend by the address opens every branch.
  def distances(seeds)
    seeds = seeds.compact.to_set
    direct = {}
    queue = []
    @transactions.each_value do |tx|
      id = tx["txid"]
      if seeds.include?(id) || tx["inputs"].any? { |i| seeds.include?(i["address"]) }
        direct[id] = 0
        queue << id
      elsif tx["outputs"].any? { |o| seeds.include?(o["address"]) }
        direct[id] = 0
      end
    end
    expanded = queue.to_set
    queue.each do |id|
      @transactions[id]["outputs"].each do |output|
        key = [id, output["index"]]
        next if conflict?(key)
        child = spender(key)
        next unless child && expanded.add?(child)
        direct[child] ||= direct.fetch(id) + 1
        queue << child
      end
    end
    direct
  end
end
