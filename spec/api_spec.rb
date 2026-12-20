require_relative "spec_helper"
RSpec.describe "Case API" do
  def request(path,body=nil,expect_code=200)
    headers={"ACCEPT"=>"application/json","X-CSRF-Token"=>@csrf.to_s}
    @http.public_send(body ? :post : :get,"/api/v1/"+path,params:body,headers:,as: :json)
    expect(@http.response.status).to eq(expect_code), "#{@http.response.status} #{@http.response.headers} #{@http.response.body.first(600)}"
    data=JSON.parse(@http.response.body)
    @csrf=data.dig("meta","csrf")||@csrf
    data["data"]
  end
  before do
    @http=ActionDispatch::Integration::Session.new(Rails.application)
    @http.host! "localhost"
    request("session")
    request("session/demo",{role:"Administrator"})
  end
  it "creates a case, collects files, records decisions, preserves custody and enforces locks" do
    allow(InvestigationJob).to receive(:perform_async){|id|InvestigationJob.new.perform(id)}
    c=request("cases",{title:"Test case",number:"SPEC-1",priority:"High",provider:"Demo",seeds:[Bitcoin.demo_address(0)],jurisdiction:"UK",classification:"Internal",incident:Date.current.to_s})
    path="cases/#{c['id']}/"
    rows=request(path+"transactions")
    expect(rows.size).to be>=25
    edge=request(path+"clusters").first
    request(path+"clusters/#{edge['id']}",{status:"Rejected",reason:"Shared service"})
    request(path+"osint",{title:"Reference",url:"https://example.org",type:"Research",accessed:Date.current.to_s,confidence:"Low",subject:rows[0]["txid"],quote:"Fictional"})
    file=request(path+"evidence",{name:"test.txt",source:"Fixture",content:"Reference"})
    expect(file["sha256"]).to eq(Integrity.hash("Reference"))
    request(path+"verify",{})
    expect(request(path+"custody").pluck("action")).to include("Cluster rejected","Evidence hashes verified")
    request(path+"settings",{status:"Locked",reason:"Ready"})
    request(path+"notes",{body:"no"},403)
    request("session/demo",{role:"Auditor"})
    request(path+"notes",{body:"no"},403)
    request(path+"evidence")
  end
  it "validates CSV and rejects unsafe files" do
    c=request("cases").find{|item|item["status"]=="Active"}
    url="cases/#{c['id']}/"
    expect(request(url+"preview",{name:"list.csv",content:"seed\n#{Bitcoin.demo_address(1)}\n"})["count"]).to eq(1)
    request(url+"evidence",{name:"bad.html",content:"bad",source:"fixture"},422)
    request(url+"evidence",{name:"bad.txt",content:"<script>hello</script>",source:"fixture"},422)
    request(url+"seeds",{seeds:["garbage"]},422)
  end
  it "requires enrollment on individual accounts, checks fresh codes and revokes old sessions" do
    password="TrainingAccount!2026"
    account=User.create!(name:"Test Investigator",email:"person@example.org",password:,role:"Analyst",organization:Organization.first)
    request("session/logout",{})
    allow(Authenticator).to receive(:required?).and_return(true)
    auth={email:account.email,password:}
    expect(request("session/login",auth)["enrollment_required"]).to eq(true)
    request("workspace",nil,403)
    secret=request("session/enroll",{password:})["secret"]
    otp=ROTP::TOTP.new(secret)
    request("session/confirm",{otp:"invalid"},422)
    last=otp.now
    request("session/confirm",{otp:last})
    expect(account.reload.authenticator).not_to include(secret)
    expect(request("workspace")["user"]["mfa"]).to be(true)
    request("session/disable",{password:,otp:last},403)
    request("session/logout",{})
    request("session/login",auth,422)
    request("session/login",auth.merge(otp:last),422)
    previous=Time.now
    allow(Time).to receive(:now).and_return(previous+60)
    expect(request("session/login",auth.merge(otp:otp.now))["mfa"]).to be(true)
  end
  it "protects held evidence, schedules a new review and blocks editing a locked case" do
    c=Dossier.find_by!(number:"CF-2026-018")
    path="cases/#{c.id}/"
    request(path+"retention",{action:"hold",reason:"Review pending"})
    request(path+"settings",{status:"Archived",reason:"Expired"},422)
    request(path+"retention",{action:"release",reason:"Review approved"})
    request(path+"retention",{action:"extend",reason:"Investigation ongoing"})
    expect(c.reload.reviewed_at).to be_present
    request(path+"settings",{status:"Locked",reason:"Finalized"})
    request(path+"correlate",{source:"Fixture"},403)
    request(path+"expand",{seed:c.seeds.first},403)
  end
  it "authorizes one payment record at a time and enforces case boundaries" do
    c=Dossier.find_by!(number:"CF-2026-018")
    other=Dossier.find_by!(number:"CF-2026-014")
    tx=c.txs.order(:id).first
    path="cases/#{c.id}/accounts"
    credit={simulate:true,txid:tx.txid,vout:0}
    id=request(path,credit)["id"]
    purpose={purpose:"Independent case review"}
    request("cases/#{other.id}/accounts/#{id}/disclose",purpose,404)
    request("session/demo",{role:"Analyst"})
    request(path,credit,403)
    request(path+"/#{id}/disclose",purpose,403)
    expect(request(path).to_json).not_to include("Avery Example")
    request("session/demo",{role:"Reviewer"})
    expect(request(path+"/#{id}/disclose",purpose)["holder"]).to include("fictional")
    expect(request(path+"/#{id}/review",{decision:"Supported",basis:"Issuer record corroborated"})["status"]).to eq("Supported")
    c.update!(status:"Locked",locked_at:Time.current)
    request(path+"/#{id}/disclose",purpose,403)
    request("session/demo",{role:"Auditor"})
    request(path+"/#{id}/disclose",purpose,403)
    expect(request(path)["records"].first["status"]).to eq("Supported")
  end
end
