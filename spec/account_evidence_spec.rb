require_relative "spec_helper"
require "rotp"

RSpec.describe "Custodian evidence" do
  let(:c) { Dossier.find_by!(number:"CF-2026-018") }
  let(:admin) { User.find_by!(role:"Administrator") }
  let(:reviewer) { User.find_by!(role:"Reviewer") }
  let(:tx) { c.txs.order(:id).second }
  let(:credit) { {"simulate"=>true,"txid"=>tx.txid,"vout"=>0} }
  let(:purpose) { {"purpose"=>AccountEvidence::PURPOSES.first} }
  let(:accept) { {"decision"=>"Supported","basis"=>AccountEvidence::BASES.fetch("Supported").first} }
  def evidence = AccountEvidence.new(c)

  it "joins supplemental SDN remarks by listing ID and excludes unmatched publications" do
    main=CSV.generate_line(["170","Fictional entity","-0-",*Array.new(8,""),"No address"])
    extra=CSV.generate_line(["170","Digital Currency Address - XBT #{c.seeds.first}"])+"\x1a"
    result=AddressScreen.parse_sdn(main,extra)
    expect(result["source_hashes"].size).to eq(2)
    expect(result["rows"].sole).to include("url"=>AddressScreen::COMMENTS,"entity"=>"Fictional entity")
    expect{AddressScreen.parse_sdn(main,extra.sub("170","180"))}.to raise_error(ArgumentError,/Mismatched/)
  end

  it "prevents arbitrary real data and duplicate statements in demo cases" do
    expect{evidence.import(admin,credit.merge("content"=>"sensitive"))}.to raise_error(ArgumentError)
    row=evidence.import(admin,credit)
    expect(row).to include("training"=>true,"status"=>"Awaiting review")
    expect{evidence.import(admin,credit)}.to raise_error(ArgumentError,/already/)
    expect{evidence.import(admin,credit.merge("vout"=>-1))}.to raise_error(ArgumentError)
    expect(evidence.import(admin,credit.merge("vout"=>1))["status"]).to eq("Awaiting review")
  end

  it "requires independent inspection and rejects stale drafts without exporting account details" do
    id=evidence.import(admin,credit)["id"].to_s
    expect{evidence.perform(admin,accept,id,"review")}.to raise_error(ArgumentError,/different reviewer/)
    expect{evidence.perform(reviewer,accept,id,"review")}.to raise_error(ArgumentError,/Inspect/)
    stale=Reporting.create(c,admin,{"title"=>"Prior","sections"=>["OSINT"]})
    expect(evidence.perform(reviewer,purpose,id,"disclose")["holder"]).to include("fictional")
    expect(evidence.perform(reviewer,accept,id,"review")["status"]).to eq("Supported")
    approval={"status"=>"Approved","reason"=>"Reviewed"}
    expect{Reporting.review(c,reviewer,stale,approval)}.to raise_error(ArgumentError,/fresh draft/)
    current=Reporting.create(c,admin,{"title"=>"Redacted","sections"=>["OSINT","Evidence","Custody"]})
    Reporting.review(c,reviewer,current.reload,approval)
    %w[json html csv].each do |fmt|
      text=Reporting.export(current,fmt)
      expect(text).to include("Supported","Orchard Training Service")
      expect(text).not_to include("Avery Example")
      expect(text).not_to include("TRAINING-042")
    end
    expect(Reporting.export(current,"pdf")).to start_with("%PDF")
    expect(Workspace.case_data(c).to_json).not_to include("Avery Example")
    expect(c.events.where(action:"Restricted account viewed").count).to eq(1)
  end

  context "with a private installation and temporary test keys" do
    let(:signer){ OpenSSL::PKey.generate_key("ED25519") }
    let(:payment){ evidence.source.payment(tx.txid,0) }
    let(:claim){ {"issuer"=>"demo-bank","payment"=>payment,"holder"=>"Fictional Holder","account_ref"=>"ACCT-91824",
      "record_ref"=>"R-912","issued_at"=>Time.current.to_i-5,"expires_at"=>1.day.from_now.to_i} }
    def signed(data=claim,key=signer)
      raw=JSON.generate(data)
      JSON.generate(issuer:"demo-bank",payload:Base64.strict_encode64(raw),signature:Base64.strict_encode64(key.sign(nil,CustodianReceipt::PREFIX+raw)))
    end
    def ingest(body=claim)
      evidence.import(admin,{"content"=>signed(body)})
    end
    around do |example|
      Tempfile.create do |file|
        old=ENV.values_at("ACCOUNT_ISSUERS_FILE","ACCOUNT_VAULT_KEY")
        begin
          ENV["ACCOUNT_ISSUERS_FILE"]=file.path
          ENV["ACCOUNT_VAULT_KEY"]=Base64.strict_encode64(SecureRandom.random_bytes(32))
          file.write({c.organization_id.to_s=>{"demo-bank"=>{institution:"Fixture Custodian",public_key:signer.public_to_pem}}}.to_json)
          file.flush
          example.run
        ensure
          ENV["ACCOUNT_ISSUERS_FILE"],ENV["ACCOUNT_VAULT_KEY"]=old
        end
      end
    end
    before do
      stub_const("CryptoForensics::DEMO",false)
      stub_const("CryptoForensics::DEPLOYED",true)
      c.update!(provider:"Import")
    end
    it "authenticates the issuer and binds all payment fields, amount, dates and case" do
      expect(evidence.source.mode).to eq("Signed")
      expect{evidence.import(admin,{"content"=>signed(claim,OpenSSL::PKey.generate_key("ED25519"))})}.to raise_error(ArgumentError)
      {"scope"=>"wrong","sats"=>1,"address"=>c.seeds.first,"block_time"=>0,"vout"=>1,"network"=>"synthetic","block_hash"=>"bad"}.each do |k,v|
        expect{ingest(claim.merge("payment"=>payment.merge(k=>v)))}.to raise_error(ArgumentError)
      end
      expect{ingest(claim.merge("expires_at"=>1.second.ago.to_i))}.to raise_error(ArgumentError)
      expect{ingest(claim.merge("issued_at"=>1.day.from_now.to_i))}.to raise_error(ArgumentError)
      expect{ingest(claim.merge("issuer"=>"other"))}.to raise_error(ArgumentError)
      expect(AccountLink.where(case_id:c.id)).to be_empty
    end
    it "encrypts at rest and requires a fresh authenticator code to open each private view" do
      row=ingest
      id=row["id"].to_s
      expect(Integrity.read(c.files.find(row["evidence_item_id"]))).not_to include("Fictional Holder","ACCT-91824",Base64.strict_encode64(claim.to_json))
      expect{evidence.perform(reviewer,purpose,id,"disclose")}.to raise_error(ArgumentError,/authenticator/)
      secret=ROTP::Base32.random
      reviewer.update!(authenticator:Authenticator.cipher.encrypt_and_sign(secret,purpose:"user-#{reviewer.id}"))
      request=purpose.merge("otp"=>ROTP::TOTP.new(secret).now)
      expect(evidence.perform(reviewer,request,id,"disclose")["holder"]).to eq("Fictional Holder")
      expect{evidence.perform(reviewer,request,id,"disclose")}.to raise_error(ArgumentError,/fresh/)
      expect(evidence.perform(reviewer,accept,id,"review")["status"]).to eq("Supported")
      expect(Workspace.case_data(c).to_json).not_to include("Fictional Holder")
      ENV.delete("ACCOUNT_ISSUERS_FILE")
      expect(evidence.panel[:records].first["status"]).to eq("Source unavailable")
    end
    it "blocks competing receipts until explicitly resolved and prevents automatic reinstatement" do
      first=ingest["id"].to_s
      allow(Authenticator).to receive(:verify!)
      reviewer.update!(authenticator:"test")
      evidence.perform(reviewer,purpose,first,"disclose")
      evidence.perform(reviewer,accept,first,"review")
      other=ingest(claim.merge("account_ref"=>"ACCT-200"))["id"].to_s
      expect(evidence.panel[:records].pluck("status").uniq).to eq(["Competing records"])
      expect{evidence.perform(reviewer,accept,first,"review")}.to raise_error(ArgumentError,/competing/)
      evidence.perform(reviewer,{"decision"=>"Excluded","basis"=>"Custodian correction"},other,"review")
      expect(evidence.panel[:records].pluck("status")).to eq(["Excluded","Review again"])
      expect{evidence.perform(reviewer,accept,other,"review")}.to raise_error(ArgumentError)
    end
    it "fails closed on changed encryption keys and expired records" do
      row=AccountLink.find(ingest["id"])
      ENV["ACCOUNT_VAULT_KEY"]=Base64.strict_encode64(SecureRandom.random_bytes(32))
      expect{evidence.source.read(row)}.to raise_error(ArgumentError,/verify/)
      allow(Time).to receive(:now).and_return(2.days.from_now.to_time)
      expect(evidence.status(row)).to eq("Expired")
      expect{evidence.source.read(row)}.to raise_error(ArgumentError,/expired/)
    end
  end
end
