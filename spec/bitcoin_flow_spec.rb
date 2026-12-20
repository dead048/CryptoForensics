require_relative "spec_helper"

RSpec.describe BitcoinFlow do
  let(:dossier) { Dossier.find_by!(number: "CF-2026-018") }
  let(:user) { User.find_by!(role: "Administrator") }
  let(:rows) { DemoProvider.new.rows.first(4).map { |r| Bitcoin.normalize(r).as_json } }
  let(:payment) { rows.fetch(1) }
  let(:recipient) { payment["outputs"][0]["address"] }
  let(:other) { payment["outputs"][1]["address"] }
  let(:other_spend) { rows.fetch(3) }

  def run_for(kind, seed, txs)
    snapshot = Analysis.snapshot(dossier).merge(
      "txs"=>txs, "seeds"=>[seed],
      "labels"=>[{"id"=>1,"verified"=>true,"category"=>"Exchange","address"=>other}],
      "osint"=>[{"subject"=>other,"id"=>2,"info"=>{"confidence"=>"High"}}]
    )
    dossier.runs.create!(user:user, status:"Running", kind:kind, config:Analysis.config(dossier,{"seed"=>seed}),
                         snapshot:snapshot, sha256:Integrity.hash(snapshot), quality:95)
  end

  it "stops at an address with no known spend even if a co-recipient spent their funds" do
    run = run_for("Trace", recipient, [payment,other_spend])
    expect(Traversal.hop(run)).to be(true)
    expect(TracePath.where(analysis_run_id:run.id).pluck(:address,:value,:reason)).to eq(
      [[recipient,payment["outputs"][0]["value"],"No spend in snapshot"]]
    )
  end

  it "does not attach the co-recipient's service, intelligence or subsequent activity to this address" do
    run = run_for("Analysis", recipient, [payment,other_spend])
    Analysis.call(run)
    rows = Finding.where(analysis_run_id:run.id)
    expect(rows.pluck(:subject)).to eq([payment["txid"]])
    info = rows.first.info
    expect(info.values_at("rule","amount","sources","labels")).to eq(["high",825_000_000,[],[]])
    expect(info["signals"]).not_to include("retention","osint")
  end

  it "keeps all outputs for a transaction seed and follows the exact spent output" do
    run = run_for("Trace", payment["txid"], [other_spend,payment])
    expect(Traversal.hop(run)).to be(false)
    expect(Traversal.hop(run)).to be(true)
    paths = TracePath.where(analysis_run_id:run.id)
    expect(paths.where(hop:1).pluck(:address)).to match_array([recipient,other])
    expect(paths.where(hop:1,address:other).pluck(:output_index,:spending_txid)).to eq([[1,other_spend["txid"]]])
    expect(paths.where(hop:2).distinct.pluck(:txid)).to eq([other_spend["txid"]])
    expect(BitcoinFlow.new([other_spend,payment]).distances([payment["txid"]])[other_spend["txid"]]).to eq(1)
  end

  it "does not choose arbitrarily between two conflicting spends of one output" do
    alternate = other_spend.merge("txid"=>"7"*64)
    run = run_for("Trace", payment["txid"], [payment,other_spend,alternate])
    expect(Traversal.hop(run)).to be(true)
    expect(TracePath.find_by!(analysis_run_id:run.id,address:other).reason).to eq("Conflicting spend evidence")
  end
  it "follows the referenced output for matching scripts without inventing a wallet" do
    parent=payment.deep_dup
    child=other_spend.deep_dup
    parent["outputs"][1].merge!("address"=>nil,"hex"=>"4102ac")
    child["inputs"].first.merge!("address"=>nil,"hex"=>"4102AC")
    run=run_for("Trace",parent["txid"],[parent,child])
    expect(Traversal.hop(run)).to be(false)
    expect(Traversal.hop(run)).to be(true)
    expect(BitcoinFlow.new([parent,child]).script_links.first).to include(a:parent["txid"],b:child["txid"],index:1)
    child["inputs"].first["hex"]="4103ac"
    expect(BitcoinFlow.new([parent,child]).script_links).to be_empty
    child["inputs"].first.delete("hex")
    expect(BitcoinFlow.new([parent,child]).script_links).to be_empty
  end
end
