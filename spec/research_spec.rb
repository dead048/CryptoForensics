require_relative "spec_helper"

RSpec.describe "Reference sources, benchmarking and approval" do
  let(:user){User.find_by!(role:"Administrator")}
  let(:c){Dossier.find_by!(number:"CF-2026-018")}
  let(:demo){DemoProvider.new}
  it "checks public indicators locally, records proof and only adds new exact matches" do
    raw=CSV.generate_line(["100","Test listing","-0-",*Array.new(8,""),"Digital Currency Address - XBT #{c.seeds.first}; Digital Currency Address - XBT junk123"])
    parsed=AddressScreen.parse_sdn(raw)
    expect(parsed["skipped"]).to eq(1)
    allow(AddressScreen).to receive(:public_list).and_return(parsed)
    summary=AddressScreen.apply(c,user,{"source"=>"OFAC"})
    expect(summary).to include("added"=>1,"matches"=>1,"hash"=>Integrity.hash(raw))
    expect(Observation.where(case_id:c.id,status:"Requires review").find{|row|row.info["evidence"]==summary["evidence"]}.info["entity"]).to eq("Test listing")
    expect(AddressScreen.apply(c,user,{"source"=>"OFAC"})["added"]).to eq(0)
    expect(JSON.parse(Integrity.read(c.files.find(summary["evidence"])))["matches"].first["address"]).to eq(c.seeds.first)
  end
  it "only retains matching rows from an authorized list" do
    body={"source"=>"CSV","name"=>"list.csv","content"=>"address,entity,reference,url\n#{c.seeds.first},Test entity,Fixture,https://example.org/1\n#{Bitcoin.demo_address(999)},Unrelated,Fixture,https://example.org/2\n"}
    result=AddressScreen.apply(c,user,body)
    expect(result.values_at("matches","added")).to eq([1,1])
    expect(Integrity.read(c.files.find(result["evidence"]))).not_to include("Unrelated")
    expect{AddressScreen.apply(c,user,body.merge("content"=>"wrong\ninput"))}.to raise_error(ArgumentError)
  end
  it "runs a labeled external ledger and measures provider errors only from supplied counts" do
    ledger=demo.rows.take(4)
    truth={"version"=>"custom-1","ledger"=>ledger,"seed"=>demo.addresses.first,"clusters"=>[],"change"=>[],"transactions"=>ledger.pluck("txid"),"provider_attempts"=>5,"provider_failures"=>1}
    exp=Evaluation.run(user,{"dataset"=>truth,"disable"=>["change"]})
    expect(exp["result"]).to include("provider_error_rate"=>0.2,"size"=>4,"trace_coverage"=>1.0,"disabled"=>["change"])
    expect(Experiment.find(exp["id"]).dataset).to eq(truth)
    expect(Evaluation.run(user,{})["result"]["provider_error_rate"]).to be_nil
    expect{Evaluation.run(user,{"dataset"=>truth.merge("seed"=>Bitcoin.demo_address(999))})}.to raise_error(ArgumentError,/absent/)
  end
  it "captures every flow and verifies approval against a separate trusted public key" do
    key=OpenSSL::PKey.generate_key("ED25519")
    Tempfile.create do |f|
      f.write(key.private_to_pem)
      f.flush
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("REPORT_SIGNING_KEY_FILE").and_return(f.path)
      r=Reporting.create(c,user,{"title"=>"Flow test","sections"=>["Graph"]})
      expect(r.snapshot["flow"].size).to eq(c.txs.count)
      expect(r.snapshot["flow"].sum{|t|t["outputs"].size}).to eq(c.txs.sum{|t|t.outputs.size})
      Reporting.review(c,User.find_by!(role:"Reviewer"),r,{"status"=>"Approved","reason"=>"Checked"})
      pub=OpenSSL::PKey.read(key.public_to_pem)
      expect(ApprovalSignature.valid?(r.seal,r.reload.signature,pub)).to be(true)
      expect(ApprovalSignature.valid?("0"*64,r.signature,pub)).to be(false)
    end
  end
end
