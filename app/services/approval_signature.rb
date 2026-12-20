require "openssl"
require "base64"
class ApprovalSignature
  def self.payload(seal)
    "CryptoForensics approval v1\n#{seal}"
  end
  def self.sign(seal)
    file=ENV["REPORT_SIGNING_KEY_FILE"]
    return nil if file.blank?
    key=OpenSSL::PKey.read(File.binread(file))
    raise ArgumentError,"Use an Ed25519 signing key" unless key.oid=="ED25519"
    {algorithm:"Ed25519",key_id:Integrity.hash(key.public_to_der),value:Base64.strict_encode64(key.sign(nil,payload(seal)))}
  end
  def self.valid?(seal,signature,key)
    key.oid=="ED25519" && signature.fetch("algorithm")=="Ed25519" &&
      Integrity.hash(key.public_to_der)==signature.fetch("key_id") &&
      key.verify(nil,Base64.strict_decode64(signature.fetch("value")),payload(seal))
  rescue OpenSSL::OpenSSLError,ArgumentError,KeyError
    false
  end
end
