require_relative "spec_helper"

RSpec.describe HistoryCollector do
  let(:user){ User.find_by!(role:"Administrator") }
  let(:demo){ DemoProvider.new }
  let(:tx){ demo.rows.first }
  let(:address){ demo.addresses.first }
  let(:c){ Dossier.create!(number:"LEDGER-25",provider:"Mempool",organization:user.organization,owner:user,incident:Date.current,title:"History",priority:"Low",classification:"Test",jurisdiction:"UK",seeds:[address,tx["txid"]]) }
  let(:client){instance_double(BlockchainProviders::PublicProvider)}
  def response(value)
    [value,value.to_json,Time.current.iso8601,"/fixture"]
  end
  def start(options={})
    HistoryCollector.start(c,user,{"seed"=>address,"history"=>true}.merge(options))
  end
  def perform(r)
    InvestigationJob.new.perform(r.id)
    r.reload
  end
  before do
    allow(BlockchainProviders::PublicProvider).to receive(:new).with("Mempool").and_return(client)
  end
  it "records the page cursor with the evidence and resumes without re-requesting the first page" do
    page=25.times.map{|i|tx.merge("txid"=>Integrity.hash(i.to_s))}
    expect(client).to receive(:address).once.and_return(response(page))
    expect(client).to receive(:older).with(address,page.last["txid"]).once.and_return(response([tx]))
    r=perform(start("batch"=>1))
    expect([r.status,r.progress["pending"],c.txs.count]).to eq(["Paused",1,25])
    r.update!(status:"Queued")
    expect(perform(r).status).to eq("Completed")
    expect(c.txs.count).to eq(26)
    expect(r.snapshot["collection"]).to include("history_end"=>true,"pages"=>2)
    expect(c.files.count).to eq(2)
  end
  it "collects an exact downstream spend and keeps the original output evidence" do
    child=demo.rows[1]
    allow(client).to receive(:transaction).with(tx["txid"]).and_return(response(tx))
    allow(client).to receive(:outspends).with(tx["txid"]).and_return(response([{"spent"=>true,"txid"=>child["txid"]}]))
    allow(client).to receive(:transaction).with(child["txid"]).and_return(response(child))
    r=perform(start("seed"=>tx["txid"],"follow"=>true,"hops"=>1))
    expect([r.status,c.txs.count,r.hop,r.progress["fetched"]]).to eq(["Completed",2,1,3])
    expect(c.files.pluck(:source).uniq).to eq(["Mempool"])
  end
  it "rejects a downstream transaction that did not spend the recorded outpoint" do
    child=demo.rows.last
    allow(client).to receive(:transaction).with(tx["txid"]).and_return(response(tx))
    allow(client).to receive(:outspends).and_return(response([{"spent"=>true,"txid"=>child["txid"]}]))
    allow(client).to receive(:transaction).with(child["txid"]).and_return(response(child))
    r=perform(start("seed"=>tx["txid"],"follow"=>true))
    expect(r.status).to eq("Failed")
    expect(r.error).to include("conflicts")
    expect(c.txs.count).to eq(1)
  end
  it "requires explicit fallback permission and identifies the replacement in custody and quality records" do
    alternate=instance_double(BlockchainProviders::PublicProvider)
    allow(BlockchainProviders::PublicProvider).to receive(:new).with("Blockstream").and_return(alternate)
    allow(client).to receive(:address).and_raise(BlockchainProviders::Failure,"Outage")
    expect(alternate).to receive(:address).once.and_return(response([tx]))
    expect(perform(start).status).to eq("Failed")
    r=perform(start("fallback"=>true))
    expect(r.status).to eq("Completed")
    expect(c.files.first.source).to eq("Blockstream")
    expect(c.files.first.metadata["primary_error"]).to eq("Outage")
    expect(r.warnings.join).to include("Alternate source")
    expect(c.events.pluck(:action)).to include("Alternate provider used")
  end
  it "requeues on a local quota and leaves the cursor in place" do
    allow(client).to receive(:address).and_raise(BlockchainProviders::Throttled)
    r=start
    expect(InvestigationJob).to receive(:perform_in).with(anything,r.id)
    expect(perform(r).status).to eq("Queued")
    expect(r.progress["pending"]).to eq(1)
  end
  it "validates the Bitcoin contract and refuses unsupported chains" do
    chain=ChainAdapter.for("Bitcoin")
    expect(chain.unit[:per_coin]).to eq(100_000_000)
    expect(chain.address?(address)).to be(true)
    expect(chain.relationships(chain.normalize(tx).deep_stringify_keys).size).to eq(1)
    expect(chain.normalize_block({"id"=>tx["txid"],"height"=>0,"timestamp"=>12})[:time].to_i).to eq(12)
    expect{ChainAdapter.for("Ethereum")}.to raise_error(ArgumentError,/Not supported/)
  end
end
