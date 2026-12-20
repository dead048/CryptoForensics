# Preserve each input and output once. Avoid constructing an input x output
# product, which can imply payment allocations that the ledger cannot prove.
class FlowExhibit
  def self.capture(txs)
    txs.map do |t|
      {"txid"=>t["txid"],
       "inputs"=>t["inputs"].map{|i|i.slice("address","value","prev","vout","coinbase")},
       "outputs"=>t["outputs"].map{|o|o.slice("index","address","value")}}
    end
  end
  def self.records(rows)
    rows.map do |t|
      inputs=t["inputs"].map{|i| i["coinbase"] ? "Coinbase" : "From #{i["prev"]}:#{i["vout"]} | #{i["address"]||"script"} | #{i["value"]} sat"}
      outputs=t["outputs"].map{|o|"Output #{o["index"]} | #{o["address"]||"script"} | #{o["value"]} sat"}
      [t["txid"],*inputs,*outputs].join("\n")
    end
  end
  def self.brief(id)
    id ? "#{id.first(9)}...#{id.last(6)}" : "Script or coinbase"
  end
  def self.diagram(pdf,rows)
    return if rows.blank?
    pdf.start_new_page
    pdf.fill_color "162B49"
    pdf.text "Payment flow overview",size:19,style: :bold
    pdf.move_down 9
    pdf.text "First #{[rows.size,6].min} of #{rows.size} transactions in scope. The flow register contains every recorded input and output. Input contributions to individual outputs are unknown.",size:10,leading:3
    pdf.move_down 24
    rows.first(6).each do |t|
      y=pdf.cursor
      pdf.fill_color "E8F0FC"
      pdf.fill_rounded_rectangle [170,y-9],161,48,4
      pdf.fill_color "162B49"
      pdf.text_box brief(t["txid"]),at:[177,y-18],width:147,align: :center,size:10,style: :bold
      pdf.text_box "Inputs #{t["inputs"].size}  /  Outputs #{t["outputs"].size}",at:[177,y-35],width:147,align: :center,size:9
      %w[inputs outputs].each_with_index do |key,side|
        rows_for_side=t[key]
        rows_for_side.first(3).each_with_index do |item,i|
          yy=y-30+( [rows_for_side.size,3].min-1)*11-i*22
          pdf.stroke_color "5781BB"
          pdf.stroke_line(side==0 ? [128,yy] : [331,y-32],side==0 ? [170,y-32] : [373,yy])
          x=side==0 ? 0 : 376
          pdf.text_box brief(item["address"]),at:[x,yy+8],width:125,size:8,style: :bold
          pdf.text_box "#{item["value"]} sat",at:[x,yy-2],width:125,size:8 unless item["coinbase"]
        end
        pdf.text_box "+ #{rows_for_side.size-3} more",at:[side==0 ? 0 : 376,y-66],size:8 if rows_for_side.size>3
      end
      pdf.move_down 96
    end
  end
end
