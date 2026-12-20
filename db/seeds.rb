if CryptoForensics::DEMO && !Organization.exists?(slug:"northstar")
  ActiveRecord::Base.transaction do
    org=Organization.create!(name:"Digital Forensics Unit",slug:"northstar",jurisdiction:"United Kingdom",settings:{"evaluation"=>true})
    people=User::ROLES.zip(["Alex Morgan","Jordan Ellis","Sam Chen","Maya Brooks","Robin Hart"]).map do |role,name|
      User.create!(organization:org,email:"#{role.downcase}@demo.test",name:,role:,password:"ForensicsDemo!26")
    end
    admin,lead,analyst,reviewer=people
    [ ["Blackridge Logistics", "CF-2026-018","Blackridge","Critical",28],["Northwind Medical","CF-2026-014","Nightfall","High",46],["Cobalt Systems","CF-2026-009","Cobalt","Medium",73] ].reverse.each_with_index do |(title,num,family,priority,days),index|
      seed=Bitcoin.demo_address(index==2 ? 0 : 180+index)
      c=Dossier.create!(organization:org,title:,number:num,owner:[analyst,lead,admin][index],provider:"Demo",status:"Active",seeds:[seed],jurisdiction:org.jurisdiction,incident:Date.current-days,classification:"Confidential",priority:,family:,description:"Examine the reported payment to #{family}. Trace subsequent Bitcoin outputs and document potential service interactions.",retention:365)
      CaseMembership.create!(case_id:c.id,user_id:analyst.id)
      AuditLog.record(lead,c,"Case created",num)
      if index==2
        [[0,"Reported payment","Ransomware"],[9,"Harbor Exchange","Exchange"],[7,"Mixing service","Mixer"],[12,"Summit Exchange","Exchange"]].each do |i,label,category|
          EntityLabel.create!(organization_id:org.id,address:Bitcoin.demo_address(i),label:,category:,source:"https://example.org/fictional/#{i}",verified:true,confidence:"High")
        end
      end
      [ ["Incident response bulletin","High",seed],["Service flow observation","Medium",DemoProvider.new(seed).addresses[9]] ].each_with_index do |(name,confidence,subject),i|
        info={title:name,url:"https://example.org/synthetic/#{num}/#{i}",type:"Incident report",quote:"Fictional reference to the observed #{i==0 ? 'payment address' : 'service endpoint'}. Requires independent corroboration.",subject:,confidence:,published:c.incident.to_s,accessed:Date.current.to_s}
        Observation.create!(case_id:c.id,title:name,subject:,user_id:analyst.id,status:"Analyst observation",info:,sha256:Integrity.hash(info))
      end
      run=InvestigationJob.create_run(c,admin,"Ingestion")
      InvestigationJob.new.perform(run.id)
      raise run.error unless run.reload.status=="Completed"
      c.edges.order(:id).first(3).each_with_index do |row,i|
        state=%w[Accepted Rejected Unresolved][i]
        reason=["Transaction reviewed. Retain as candidate relationship.","Shared custody cannot be excluded.","Corroboration pending."][i]
        row.update!(status:state,info:row.info.merge(decisions:[{actor:analyst.name,at:Time.current.iso8601,decision:state,reason:}]))
        AuditLog.record(analyst,c,"Cluster #{state.downcase}",row.id,{reason:})
      end
      CaseNote.create!(case_id:c.id,user_id:lead.id,title:"Review common inputs against the source register before making any attribution.",status:"Open")
      if index!=1
        r=Reporting.create(c,analyst,{"title"=>"#{title} payment flow","audience"=>"Investigative review"})
        if index==0
          Reporting.review(c,reviewer,r,{"status"=>"Approved","reason"=>"Reviewed against the fictional evidence manifest."})
          c.update!(status:"Locked",locked_at:Time.current)
          AuditLog.record(lead,c,"Case locked",num)
        end
      end
    end
  end
end
