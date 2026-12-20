require "openssl"
require "base64"

# The authority for account information is an institution outside this application.
# No trust material comes from the imported file. The original signed envelope is
# encrypted before entering the evidence store, including in local deployments.
class CustodianReceipt
  PREFIX = "CryptoForensics account receipt v1\n".b.freeze
  FORMAT = "cf-bitcoin-credit/1"
  LIMIT = 16_384
  FIELDS = %w[issuer payment issued_at expires_at account_ref record_ref holder].sort.freeze
  attr_reader :case_record, :issuers, :mode

  def initialize(c)
    @case_record=c
    @issuers={}
    @mode="Unavailable"
    if CryptoForensics::DEMO
      @mode="Training" if c.provider=="Demo"
      return
    end
    return if c.provider=="Demo" || !CryptoForensics::DEPLOYED
    config=JSON.parse(File.binread(ENV.fetch("ACCOUNT_ISSUERS_FILE")),allow_duplicate_key:false)
    directory=config.fetch(c.organization_id.to_s)
    raise ArgumentError unless directory.is_a?(Hash) && directory.present?
    secret=Base64.strict_decode64(ENV.fetch("ACCOUNT_VAULT_KEY"))
    raise ArgumentError unless secret.bytesize==32
    @cipher=ActiveSupport::MessageEncryptor.new(secret,cipher:"aes-256-gcm",serializer:JSON)
    directory.each do |id,entry|
      pem=entry.fetch("public_key")
      name=entry.fetch("institution")
      raise ArgumentError unless id.match?(/\A[a-z0-9_-]{1,50}\z/) && pem.is_a?(String) && pem.start_with?("-----BEGIN PUBLIC KEY-----") &&
        name.is_a?(String) && name.strip.length.between?(1,100)
      key=OpenSSL::PKey.read(pem)
      raise ArgumentError unless key.oid=="ED25519"
      @issuers[id]={key:,name:,fingerprint:Integrity.hash(key.public_to_der)}
    end
    @mode="Signed"
  rescue KeyError, TypeError, SystemCallError, JSON::ParserError, ArgumentError, OpenSSL::OpenSSLError, NoMethodError
    @issuers={}
    @mode="Unavailable"
  end

  def payment(txid,vout)
    raise ArgumentError,"Choose a transaction output." unless Bitcoin.txid?(txid) && vout.is_a?(Integer) && vout>=0
    tx=case_record.txs.find_by!(txid:)
    output=tx.outputs[vout]
    unless tx.state=="Confirmed" && tx.time && output && output["value"].positive? && Bitcoin.address?(output["address"])
      raise ArgumentError,"Choose a confirmed output with a decoded address and positive value."
    end
    Integrity.read(case_record.files.find(tx.evidence_item_id))
    {"format"=>FORMAT,"scope"=>case_record.account_scope,"network"=>mode=="Training" ? "synthetic" : "bitcoin-mainnet",
      "txid"=>txid,"vout"=>vout,"address"=>output["address"],"sats"=>output["value"],
      "block_hash"=>tx.block_hash,"block_time"=>tx.time.to_i}
  end

  def verify(envelope)
    raise ArgumentError,"Signed records require a configured private deployment." unless mode=="Signed"
    raise ArgumentError unless envelope.is_a?(String) && envelope.bytesize.between?(1,LIMIT)
    wrapper=JSON.parse(envelope,allow_duplicate_key:false)
    raise ArgumentError unless wrapper.is_a?(Hash) && wrapper.keys.sort==%w[issuer payload signature]
    issuer=issuers.fetch(wrapper["issuer"])
    bytes=Base64.strict_decode64(wrapper.fetch("payload"))
    signature=Base64.strict_decode64(wrapper.fetch("signature"))
    raise ArgumentError unless issuer[:key].verify(nil,signature,PREFIX+bytes)
    data=JSON.parse(bytes,allow_duplicate_key:false)
    raise ArgumentError unless data.is_a?(Hash) && data.keys.sort==FIELDS && data["issuer"]==wrapper["issuer"]
    %w[account_ref holder record_ref].each do |field|
      value=data[field]
      raise ArgumentError unless value.is_a?(String) && value.strip.length.between?(1,140) && !value.match?(/[\p{Cc}\p{Cf}]/)
    end
    issued,expires=data.values_at("issued_at","expires_at")
    claim=data.fetch("payment")
    raise ArgumentError unless claim.is_a?(Hash) && claim["sats"].is_a?(Integer) && claim["block_time"].is_a?(Integer)
    raise ArgumentError unless issued.is_a?(Integer) && expires.is_a?(Integer) && issued.between?(claim["block_time"],Time.current.to_i) &&
      expires>Time.current.to_i && expires<=issued+90.days.to_i
    # The comparison is strict for every field, including amount, output index,
    # case binding, confirmation block, timestamp and receiving address.
    raise ArgumentError unless claim.eql?(payment(claim["txid"],claim["vout"]))
    [data,issuer,Integrity.hash(bytes)]
  rescue KeyError, TypeError, ArgumentError, OpenSSL::OpenSSLError, JSON::ParserError, EncodingError, NoMethodError, ActiveRecord::RecordNotFound
    raise ArgumentError,"Record rejected. Check issuer, signature, validity dates, case and exact confirmed payment."
  end

  def simulated(txid,vout)
    raise ArgumentError,"Training records are restricted to fictional cases." unless mode=="Training"
    pay=payment(txid,vout)
    data={"issuer"=>"training","payment"=>pay,"issued_at"=>Time.current.to_i,"expires_at"=>30.days.from_now.to_i,
      "holder"=>"Avery Example (fictional)","account_ref"=>"TRAINING-042","record_ref"=>"DEMO-#{txid.first(8)}-#{vout}"}
    [data,{name:"Orchard Training Service",fingerprint:"Simulation only"},Integrity.hash(pay)]
  end

  def seal(raw,digest)
    @cipher.encrypt_and_sign(raw,purpose:"#{case_record.account_scope}/#{digest}")
  end

  def current?(row)
    return mode=="Training" if row.training
    issuer=issuers[row.issuer]
    mode=="Signed" && issuer && issuer[:fingerprint]==row.fingerprint && issuer[:name]==row.institution
  end

  def read(row)
    raise ArgumentError,"Account source unavailable or expired." unless current?(row) && row.expires_at>Time.current
    read_checked(row)
  end

  private
  def read_checked(row)
    file=case_record.files.find(row.evidence_item_id)
    stored=Integrity.read(file)
    if row.training
      data=JSON.parse(stored)
      raise ArgumentError unless data["payment"]==payment(row.txid,row.vout)
    else
      envelope=@cipher.decrypt_and_verify(stored,purpose:"#{case_record.account_scope}/#{row.digest}")
      data,_,digest=verify(envelope)
      raise ArgumentError unless digest==row.digest && data["issuer"]==row.issuer
    end
    data.slice("holder","account_ref","record_ref")
  rescue ActiveSupport::MessageEncryptor::InvalidMessage, JSON::ParserError, ArgumentError, SystemCallError
    raise ArgumentError,"Unable to verify the receipt, source or stored evidence. Recheck before use."
  end
end
