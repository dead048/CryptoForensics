require_relative "spec_helper"

RSpec.describe "Scheduled maintenance" do
  let(:c){ Dossier.find_by!(number:"CF-2026-018") }
  let(:user){ User.find_by!(role:"Administrator") }
  it "preserves a held case and archives it after release without removing files" do
    files=c.files.ids
    c.update!(reviewed_at:10.days.ago,retention:1,hold_reason:"Active review")
    load Rails.root.join("bin/maintenance")
    expect(c.reload.status).to eq("Active")
    c.update!(hold_reason:nil)
    load Rails.root.join("bin/maintenance")
    expect(c.reload.status).to eq("Archived")
    expect(c.files.ids).to match_array(files)
    expect(c.events.first.action).to eq("Automatic retention archive")
  end
  it "requeues an interrupted trace once and keeps paused work paused" do
    r=InvestigationJob.create_run(c,user,"Trace",{})
    r.update!(status:"Running",updated_at:20.minutes.ago)
    expect(InvestigationJob).to receive(:enqueue).with(r).once
    load Rails.root.join("bin/maintenance")
    expect(r.reload.status).to eq("Queued")
    r.update!(status:"Paused",updated_at:20.minutes.ago)
    load Rails.root.join("bin/maintenance")
    expect(r.reload.status).to eq("Paused")
  end
  it "accepts the distributed screening and research examples" do
    sample=Rails.root.join("examples")
    result=AddressScreen.apply(c,user,{"source"=>"CSV","name"=>"address-list.csv","content"=>File.read(sample.join("address-list.csv"))})
    expect(result["matches"]).to eq(1)
    test=Evaluation.run(user,{"dataset"=>JSON.parse(File.read(sample.join("benchmark.json")))})
    expect(test.dig("result","trace_coverage")).to eq(1.0)
  end
end
