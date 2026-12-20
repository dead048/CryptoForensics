require_relative "spec_helper"

RSpec.describe "Bitcoin investigation" do
  let(:admin){ User.find_by!(role:"Administrator") }
  let(:reviewer){ User.find_by!(role:"Reviewer") }
  let(:auditor){ User.find_by!(role:"Auditor") }
  let(:c){ Dossier.find_by!(number:"CF-2026-018") }
  let(:demo){DemoProvider.new}
  it "checks the Bitcoin checksum and satoshi conversion" do
    expect(Bitcoin.address?(Bitcoin.demo_address(0))).to be(true)
    expect(Bitcoin.address?("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa")).to be(true)
    expect(Bitcoin.address?("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNZ")).to be(false)
    expect(Bitcoin.txid?("ab"*32)).to be(true)
    expect(Bitcoin.txid?("ab"*31)).to be(false)
    expect(Bitcoin.btc(123456789)).to eq("1.23456789")
    expect(Bitcoin.btc(-10)).to eq("-0.00000010")
    expect{Bitcoin.amount(0.01)}.to raise_error(ArgumentError)
  end
  it "normalizes deterministic provider records and rejects malformed data" do
    first=demo.rows.first
    expect(Bitcoin.normalize(demo.transaction(first["txid"]))[:inputs].size).to eq(1)
    expect(demo.address(demo.addresses[0]).size).to eq(2)
    expect(demo.block(first["status"]["block_hash"])).to eq(first["status"])
    expect(BlockchainProviders::BitcoinCoreRpcProvider.new.health_check[:available]).to eq(false)
    expect{Bitcoin.normalize(first.merge("fee"=>3))}.to raise_error(ArgumentError)
    expect(Integrity.hash({b:3,a:4})).to eq(Integrity.hash({a:4,b:3}))
  end
  it "detects all patterns and discounts uncertainty with a versioned model" do
    findings=c.findings.map(&:info)
    expect(findings.pluck("rule").uniq).to include("mixer","peel","fanin","fanout","change","multi","report","split","high","cashout")
    expect(findings.pluck("severity").uniq).to match_array(%w[Low Medium High Critical])
    expect(c.edges.count).to be >=3
    expect(c.edges.pluck(:subject)).not_to include(c.findings.find{|f|f.info["rule"]=="mixer"}.subject)
    findings.each do |v|
      expect(v["model"]).to eq("R1")
      expect(v["score"]).to eq([v["signals"].values.sum,100].min*v["quality"]/100)
      expect(v["warning"]).to be_present
    end
  end
  it "deduplicates analysis and reproduces a frozen snapshot" do
    original=c.current_run
    r=InvestigationJob.create_run(c,admin,"Analysis",{},"a",original:original)
    expect(InvestigationJob.create_run(c,admin,"Analysis",{},"a").id).to eq(r.id)
    InvestigationJob.new.perform(r.id)
    expect(r.reload.status).to eq("Completed")
    expect(r.sha256).to eq(original.sha256)
    expect(Finding.where(analysis_run_id:r.id).order(:id).pluck(:info)).to eq(Finding.where(analysis_run_id:original.id).order(:id).pluck(:info))
  end
  it "checkpoints a trace, skips paused runs and visits each child once" do
    r=InvestigationJob.create_run(c,admin,"Trace",{"hops"=>20})
    expect(Traversal.hop(r)).to be(false)
    r.update!(status:"Paused")
    InvestigationJob.new.perform(r.id)
    expect(r.reload.hop).to eq(1)
    r.update!(status:"Queued")
    InvestigationJob.new.perform(r.id)
    expect(r.reload.status).to eq("Completed")
    expect(r.checkpoint["seen"].uniq.size).to eq(r.checkpoint["seen"].size)
    expect(TracePath.where(analysis_run_id:r.id).maximum(:hop)).to be > 3
  end
  it "checks integrity, approval separation and all export formats" do
    expect(Integrity.hash(Integrity.read(c.files.first))).to eq(c.files.first.sha256)
    r=Reporting.create(c,admin,{"title"=>"Review"})
    rev={"status"=>"Approved","reason"=>"Evidence reviewed"}
    expect{Reporting.review(c,admin,r,rev)}.to raise_error(ArgumentError)
    Reporting.review(c,reviewer,r,rev)
    expect(r.reload.locked_at).not_to be_nil
    expect{Reporting.review(c,reviewer,r,rev)}.to raise_error(ArgumentError)
    expect(Reporting.export(r,"pdf")).to start_with("%PDF")
    %w[json csv html].each{|fmt|expect(Reporting.export(r,fmt)).to include(r.sha256)}
    expect(AuditLog.all.all?{|e|e.sha256==e.fingerprint}).to eq(true)
  end
  it "enforces assignment, auditor limits and organization isolation" do
    expect(auditor.permits?(c,:read)).to be(false)
    expect(auditor.permits?(Dossier.find_by!(status:"Locked"),:edit)).to be(false)
    other=Organization.create!(name:"Other",slug:"elsewhere")
    outsider=User.create!(name:"Pat",email:"outsider@example.org",role:"Administrator",organization:other,password:"Observer_Fixture_2026")
    expect(outsider.cases).to be_empty
    expect(outsider.permits?(c,:manage)).to be(false)
  end
  it "fails without merging another provider and retries safely" do
    live=Dossier.create!(title:"Public evidence",number:"TEST-004",provider:"Mempool",jurisdiction:"UK",incident:Date.current,priority:"Low",classification:"Internal",organization:admin.organization,owner:admin,seeds:[demo.addresses[0]])
    r=InvestigationJob.create_run(live,admin,"Ingestion")
    allow_any_instance_of(BlockchainProviders::PublicProvider).to receive(:address).and_raise(BlockchainProviders::Failure,"Unavailable")
    InvestigationJob.new.perform(r.id)
    expect(r.reload.status).to eq("Failed")
    expect(live.txs.count).to eq(0)
    allow_any_instance_of(BlockchainProviders::PublicProvider).to receive(:address).and_return([demo.rows.first(2),demo.rows.first(2).to_json,Time.current.iso8601,"/example"])
    r.update!(status:"Queued")
    InvestigationJob.new.perform(r.id)
    expect(r.reload.status).to eq("Completed")
    expect(live.txs.count).to eq(2)
    expect(r.quality).to be < 90
  end
end
