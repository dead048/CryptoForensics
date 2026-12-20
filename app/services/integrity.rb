module Integrity
  def self.canonical(v)
    case v
    when Hash then v.stringify_keys.sort.to_h.transform_values { |i| canonical(i) }
    when Array then v.map { |i| canonical(i) }
    else v
    end
  end
  def self.hash(v) = Digest::SHA256.hexdigest(v.is_a?(String) ? v : JSON.generate(canonical(v.as_json)))
  def self.bucket
    require "aws-sdk-s3"
    @bucket ||= Aws::S3::Resource.new(**{endpoint:ENV["STORAGE_ENDPOINT"].presence}.compact).bucket(ENV.fetch("STORAGE_BUCKET"))
  end
  def self.store(c,bytes)
    digest = hash(bytes)
    key = "#{c.organization_id}/#{c.id}/#{digest}"
    if ENV["STORAGE_BUCKET"].present?
      bucket.object(key).put(body:bytes,server_side_encryption:"AES256") unless bucket.object(key).exists?
    else
      path = Rails.root.join("storage",Rails.env,key)
      FileUtils.mkdir_p(path.dirname)
      File.open(path,"wx",0600){|f| f.binmode.write(bytes)} unless path.exist?
    end
    {storage_key:key,sha256:digest}
  end
  def self.read(item)
    bytes = ENV["STORAGE_BUCKET"].present? ? bucket.object(item.storage_key).get.body.read : File.binread(Rails.root.join("storage",Rails.env,item.storage_key))
    raise ArgumentError,"Integrity check failed" unless hash(bytes)==item.sha256
    bytes
  end
  def self.capture(c,user,name,source,kind,bytes,metadata={})
    props = store(c,bytes)
    row = c.files.create!(name:,source:,kind:,size:bytes.bytesize,user_id:user.id,metadata:,**props)
    AuditLog.record(user,c,"Evidence collected",row.id,{name:,sha256:row.sha256})
    row
  end
end
