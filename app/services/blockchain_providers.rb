module BlockchainProviders
  class Failure < StandardError; end
  class Throttled < Failure; end
  class Base
    def transaction(txid) = raise(NotImplementedError)
    def address(address,page:1,per_page:25) = raise(NotImplementedError)
    def block(id) = raise(NotImplementedError)
    def health_check = raise(NotImplementedError)
    def version = "Esplora/1"
  end
  class BitcoinCoreRpcProvider < Base
    def health_check = {available:false,message:"Planned adapter. RPC disabled."}
  end
  class PublicProvider < Base
    def initialize(name)
      raise Failure,"Unknown provider" unless %w[Mempool Blockstream].include?(name)
      @name = name
      @base = name=="Mempool" ? ENV.fetch("MEMPOOL_SPACE_BASE_URL","https://mempool.space/api") : "https://blockstream.info/api"
      raise Failure,"HTTPS provider required" unless URI(@base).is_a?(URI::HTTPS)
    end
    def fetch(path)
      cache = CryptoForensics::CACHE
      key = "provider:#{@name}"
      ck = "#{key}:#{Integrity.hash(@base+path)}"
      cached = cache.get(ck)
      return JSON.parse(cached) if cached
      raise Failure,"Provider cooling down. Retry in one minute." if cache.get("#{key}:fail").to_i>=3
      attempts = 0
      begin
        quota = "#{key}:#{Time.now.to_i/60}"
        used = cache.incr(quota)
        cache.expire(quota,65) if used==1
        raise Throttled,"Provider rate limit reached. Retrying next minute." if used>30
        uri = URI(@base+path)
        response = Net::HTTP.start(uri.host,uri.port,use_ssl:true,open_timeout:4,read_timeout:10){|http|http.get(uri.request_uri)}
        raise Failure,"Provider returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)
        raise Failure,"Provider response exceeds capture limit" if response.body.bytesize>8_000_000
        payload = JSON.parse(response.body)
        result = [payload,response.body,Time.current.iso8601,path]
        cache.set(ck,result.to_json,ex:120)
        cache.del("#{key}:fail")
        result
      rescue Throttled
        raise
      rescue Failure, IOError, SystemCallError, Timeout::Error, SocketError, OpenSSL::SSL::SSLError, JSON::ParserError => e
        attempts+=1
        if attempts<2 && !e.message.match?(/404|429|limit/)
          sleep(0.3*2**attempts)
          retry
        end
        cache.incr("#{key}:fail")
        cache.expire("#{key}:fail",60)
        raise Failure, (e.is_a?(Failure) ? e.message : "Provider unavailable or response invalid")
      end
    end
    def transaction(txid) = fetch("/tx/#{Bitcoin.seed(txid)}")
    def address(address,page:1,per_page:25) = fetch("/address/#{Bitcoin.seed(address)}/txs")
    def older(address,cursor)
      raise ArgumentError,"Invalid history cursor" unless Bitcoin.address?(address) && Bitcoin.txid?(cursor)
      fetch("/address/#{address}/txs/chain/#{cursor}")
    end
    def outspends(txid)
      raise ArgumentError,"Invalid transaction" unless Bitcoin.txid?(txid)
      fetch("/tx/#{txid}/outspends")
    end
    def block(id) = fetch("/block/#{Bitcoin.seed(id)}")
    def health_check
      height = fetch("/blocks/tip/height").first
      raise Failure,"Unexpected provider response" unless height.is_a?(Integer)
      {available:true,message:"Bitcoin block #{height}"}
    end
  end
end
