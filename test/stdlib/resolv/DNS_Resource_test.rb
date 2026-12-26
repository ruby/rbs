require_relative '../test_helper'
require 'resolv'
require 'socket'

module ResolvDNSResourceTestHelper
  def name(string = "example.com")
    Resolv::DNS::Name.create(string)
  end

  def encoder
    Resolv::DNS::Message::MessageEncoder.new {}
  end

  def decoder(data)
    Resolv::DNS::Message::MessageDecoder.new(data) {}
  end

  def encoded
    Resolv::DNS::Message::MessageEncoder.new { |msg| yield msg }.to_s
  end
end

class ResolvDNSResourceInstanceTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource'

  def test_ttl
    assert_send_type "() -> nil",
      Resolv::DNS::Resource::IN::A.new("127.0.0.1"), :ttl

    message = Resolv::DNS::Message.new
    message.add_answer("example.com", 60, Resolv::DNS::Resource::IN::A.new("127.0.0.1"))
    resource = Resolv::DNS::Message.decode(message.encode).answer[0][2]
    assert_send_type "() -> Integer",
      resource, :ttl
  end
end

class ResolvDNSResourceDomainNameTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::DomainName'

  def test_name
    assert_send_type "() -> Resolv::DNS::Name",
      Resolv::DNS::Resource::IN::NS.new(name), :name
  end
end

class ResolvDNSResourceDomainNameSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::NS)'

  def test_new
    assert_send_type "(Resolv::DNS::Name) -> Resolv::DNS::Resource::IN::NS",
      Resolv::DNS::Resource::IN::NS, :new, name
  end
end

class ResolvDNSResourceMXSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::MX)'

  def test_new
    assert_send_type "(Integer, Resolv::DNS::Name) -> Resolv::DNS::Resource::IN::MX",
      Resolv::DNS::Resource::IN::MX, :new, 10, name
  end
end

class ResolvDNSResourceMXTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::MX'

  def test_exchange
    assert_send_type "() -> Resolv::DNS::Name",
      Resolv::DNS::Resource::IN::MX.new(10, name), :exchange
  end
end

class ResolvDNSResourceSOASingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::SOA)'

  def test_new
    assert_send_type "(Resolv::DNS::Name, Resolv::DNS::Name, Integer, Integer, Integer, Integer, Integer) -> Resolv::DNS::Resource::IN::SOA",
      Resolv::DNS::Resource::IN::SOA, :new, name("ns.example.com"), name("admin.example.com"), 1, 2, 3, 4, 5
  end
end

class ResolvDNSResourceSOATest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::SOA'

  def soa
    Resolv::DNS::Resource::IN::SOA.new(name("ns.example.com"), name("admin.example.com"), 1, 2, 3, 4, 5)
  end

  def test_mname
    assert_send_type "() -> Resolv::DNS::Name",
      soa, :mname
  end

  def test_rname
    assert_send_type "() -> Resolv::DNS::Name",
      soa, :rname
  end
end

class ResolvDNSResourceSRVSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::SRV)'

  def test_new
    assert_send_type "(Integer, Integer, Integer, String) -> Resolv::DNS::Resource::IN::SRV",
      Resolv::DNS::Resource::IN::SRV, :new, 1, 2, 3, "example.com"
    assert_send_type "(Integer, Integer, Integer, Resolv::DNS::Name) -> Resolv::DNS::Resource::IN::SRV",
      Resolv::DNS::Resource::IN::SRV, :new, 1, 2, 3, name
  end
end

class ResolvDNSResourceSRVTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::IN::SRV'

  def test_target
    assert_send_type "() -> Resolv::DNS::Name",
      Resolv::DNS::Resource::IN::SRV.new(1, 2, 3, "example.com"), :target
  end
end

class ResolvDNSResourceWKSSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::WKS)'

  def test_new
    assert_send_type "(String, Integer, String) -> Resolv::DNS::Resource::IN::WKS",
      Resolv::DNS::Resource::IN::WKS, :new, "127.0.0.1", 6, "\x00\x01"
  end
end

class ResolvDNSResourceWKSTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::IN::WKS'

  def test_bitmap
    assert_send_type "() -> String",
      Resolv::DNS::Resource::IN::WKS.new("127.0.0.1", 6, "\x00\x01"), :bitmap
  end
end

class ResolvDNSResourceLOCSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::LOC)'

  def test_new
    assert_send_type "(String, String, String, String, String, String, String) -> Resolv::DNS::Resource::IN::LOC",
      Resolv::DNS::Resource::IN::LOC, :new, "\x00", "1m", "10000m", "10m", "42 21 54.000 N", "71 06 18.000 W", "-24m"
    assert_send_type "(String, Resolv::LOC::Size, Resolv::LOC::Size, Resolv::LOC::Size, Resolv::LOC::Coord, Resolv::LOC::Coord, Resolv::LOC::Alt) -> Resolv::DNS::Resource::IN::LOC",
      Resolv::DNS::Resource::IN::LOC, :new, "\x00",
      Resolv::LOC::Size.create("1m"), Resolv::LOC::Size.create("10000m"), Resolv::LOC::Size.create("10m"),
      Resolv::LOC::Coord.create("42 21 54.000 N"), Resolv::LOC::Coord.create("71 06 18.000 W"),
      Resolv::LOC::Alt.create("-24m")
  end
end

class ResolvDNSResourceLOCTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::LOC'

  def loc
    Resolv::DNS::Resource::IN::LOC.new("\x00", "1m", "10000m", "10m", "42 21 54.000 N", "71 06 18.000 W", "-24m")
  end

  def test_version
    assert_send_type "() -> String", loc, :version
  end

  def test_sizes
    assert_send_type "() -> Resolv::LOC::Size", loc, :ssize
    assert_send_type "() -> Resolv::LOC::Size", loc, :hprecision
    assert_send_type "() -> Resolv::LOC::Size", loc, :vprecision
  end

  def test_coordinates
    assert_send_type "() -> Resolv::LOC::Coord", loc, :latitude
    assert_send_type "() -> Resolv::LOC::Coord", loc, :longitude
  end

  def test_altitude
    assert_send_type "() -> Resolv::LOC::Alt", loc, :altitude
  end
end

class ResolvLOCAltSingletonTest < Test::Unit::TestCase
  include TestHelper
  library 'resolv'
  testing 'singleton(::Resolv::LOC::Alt)'

  def test_new
    assert_send_type "(String) -> Resolv::LOC::Alt",
      Resolv::LOC::Alt, :new, [10_000_000].pack("N")
  end

  def test_Bias
    if_ruby("4.1"..) do
      assert_const_type "Integer", "Resolv::LOC::Alt::Bias"
      assert_const_type "Integer", "Resolv::LOC::Coord::Bias"
    end
  end
end

class ResolvLOCAltTest < Test::Unit::TestCase
  include TestHelper
  library 'resolv'
  testing '::Resolv::LOC::Alt'

  def test_altitude
    assert_send_type "() -> String",
      Resolv::LOC::Alt.create("-24m"), :altitude
  end
end

class ResolvDNSResourceCAASingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::CAA)'

  def test_constants
    assert_const_type "Integer", "Resolv::DNS::Resource::CAA::TypeValue"
    assert_const_type "Integer", "Resolv::DNS::Resource::IN::CAA::TypeValue"
    assert_const_type "Integer", "Resolv::DNS::Resource::IN::CAA::ClassValue"
  end

  def test_new
    assert_send_type "(Integer, String, String) -> Resolv::DNS::Resource::IN::CAA",
      Resolv::DNS::Resource::IN::CAA, :new, 0, "issue", "ca.example.net"
  end

  def test_decode_rdata
    data = encoded { |msg| Resolv::DNS::Resource::IN::CAA.new(0, "issue", "ca.example.net").encode_rdata(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::Resource::IN::CAA",
      Resolv::DNS::Resource::IN::CAA, :decode_rdata, decoder(data)
  end
end

class ResolvDNSResourceCAATest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::CAA'

  def caa
    Resolv::DNS::Resource::IN::CAA.new(128, "issue", "ca.example.net")
  end

  def test_attributes
    assert_send_type "() -> Integer", caa, :flags
    assert_send_type "() -> String", caa, :tag
    assert_send_type "() -> String", caa, :value
  end

  def test_critical?
    assert_send_type "() -> bool", caa, :critical?
  end

  def test_encode_rdata
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      caa, :encode_rdata, encoder
  end
end

class ResolvDNSResourceServiceBindingSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::Resource::IN::ServiceBinding)'

  def test_constants
    assert_const_type "Integer", "Resolv::DNS::Resource::IN::SVCB::TypeValue"
    assert_const_type "Integer", "Resolv::DNS::Resource::IN::SVCB::ClassValue"
    assert_const_type "Integer", "Resolv::DNS::Resource::IN::HTTPS::TypeValue"
    assert_const_type "Integer", "Resolv::DNS::Resource::IN::HTTPS::ClassValue"
  end

  def test_new
    assert_send_type "(Integer, String) -> Resolv::DNS::Resource::IN::HTTPS",
      Resolv::DNS::Resource::IN::HTTPS, :new, 0, "example.com"
    assert_send_type "(Integer, Resolv::DNS::Name, Array[Resolv::DNS::SvcParam]) -> Resolv::DNS::Resource::IN::SVCB",
      Resolv::DNS::Resource::IN::SVCB, :new, 1, name, [Resolv::DNS::SvcParam::Port.new(443)]
    assert_send_type "(Integer, String, Resolv::DNS::SvcParams) -> Resolv::DNS::Resource::IN::HTTPS",
      Resolv::DNS::Resource::IN::HTTPS, :new, 1, "example.com", Resolv::DNS::SvcParams.new([Resolv::DNS::SvcParam::Port.new(443)])
  end

  def test_decode_rdata
    data = encoded do |msg|
      Resolv::DNS::Resource::IN::HTTPS.new(1, "example.com", [Resolv::DNS::SvcParam::Port.new(443)]).encode_rdata(msg)
    end
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::Resource::IN::HTTPS",
      Resolv::DNS::Resource::IN::HTTPS, :decode_rdata, decoder(data)
  end
end

class ResolvDNSResourceServiceBindingTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::Resource::IN::ServiceBinding'

  def https
    Resolv::DNS::Resource::IN::HTTPS.new(1, "example.com", [Resolv::DNS::SvcParam::ALPN.new(["h2"])])
  end

  def test_attributes
    assert_send_type "() -> Integer", https, :priority
    assert_send_type "() -> Resolv::DNS::Name", https, :target
    assert_send_type "() -> Resolv::DNS::SvcParams", https, :params
  end

  def test_modes
    assert_send_type "() -> bool", https, :alias_mode?
    assert_send_type "() -> bool", https, :service_mode?
  end

  def test_encode_rdata
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      https, :encode_rdata, encoder
  end
end

class ResolvDNSSvcParamsSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParams)'

  def test_new
    assert_send_type "() -> Resolv::DNS::SvcParams",
      Resolv::DNS::SvcParams, :new
    assert_send_type "(Array[Resolv::DNS::SvcParam]) -> Resolv::DNS::SvcParams",
      Resolv::DNS::SvcParams, :new, [Resolv::DNS::SvcParam::Port.new(443)]
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParams.new([Resolv::DNS::SvcParam::Port.new(443)]).encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParams",
      Resolv::DNS::SvcParams, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamsTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParams'

  def params
    Resolv::DNS::SvcParams.new([Resolv::DNS::SvcParam::ALPN.new(["h2"]), Resolv::DNS::SvcParam::Port.new(443)])
  end

  def test_aref
    assert_send_type "(Symbol) -> Resolv::DNS::SvcParam", params, :[], :alpn
    assert_send_type "(Integer) -> Resolv::DNS::SvcParam", params, :[], 3
    assert_send_type "(String) -> Resolv::DNS::SvcParam", params, :[], "key3"
    assert_send_type "(Symbol) -> nil", params, :[], :ipv4hint
  end

  def test_add
    assert_send_type "(Resolv::DNS::SvcParam) -> Resolv::DNS::SvcParam",
      params, :add, Resolv::DNS::SvcParam::NoDefaultALPN.new
  end

  def test_count
    assert_send_type "() -> Integer", params, :count
  end

  def test_delete
    assert_send_type "(Symbol) -> Resolv::DNS::SvcParam", params, :delete, :port
    assert_send_type "(Integer) -> nil", params, :delete, 6
  end

  def test_each
    assert_send_type "() { (Resolv::DNS::SvcParam) -> void } -> void", params, :each do end
    assert_send_type "() -> Enumerator[Resolv::DNS::SvcParam, void]", params, :each
  end

  def test_empty?
    assert_send_type "() -> bool", params, :empty?
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void", params, :encode, encoder
  end
end

class ResolvDNSSvcParamSingletonTest < Test::Unit::TestCase
  include TestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam)'

  def test_key_name
    assert_send_type "() -> Symbol", Resolv::DNS::SvcParam::ALPN, :key_name
  end

  def test_key_number
    assert_send_type "() -> Integer", Resolv::DNS::SvcParam::ALPN, :key_number
  end

  def test_ClassHash
    assert_const_type "Hash[Integer | Symbol, singleton(Resolv::DNS::SvcParam)]", "Resolv::DNS::SvcParam::ClassHash"
  end
end

class ResolvDNSSvcParamALPNSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::ALPN)'

  def test_constants
    assert_const_type "Symbol", "Resolv::DNS::SvcParam::ALPN::KeyName"
    assert_const_type "Integer", "Resolv::DNS::SvcParam::ALPN::KeyNumber"
  end

  def test_new
    assert_send_type "(Array[String]) -> Resolv::DNS::SvcParam::ALPN",
      Resolv::DNS::SvcParam::ALPN, :new, ["h2", "h3"]
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParam::ALPN.new(["h2", "h3"]).encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::ALPN",
      Resolv::DNS::SvcParam::ALPN, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamALPNTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::ALPN'

  def test_protocol_ids
    assert_send_type "() -> Array[String]",
      Resolv::DNS::SvcParam::ALPN.new(["h2", "h3"]), :protocol_ids
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      Resolv::DNS::SvcParam::ALPN.new(["h2", "h3"]), :encode, encoder
  end
end

class ResolvDNSSvcParamDoHPathSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::DoHPath)'

  def test_constants
    assert_const_type "Symbol", "Resolv::DNS::SvcParam::DoHPath::KeyName"
    assert_const_type "Integer", "Resolv::DNS::SvcParam::DoHPath::KeyNumber"
  end

  def test_new
    assert_send_type "(String) -> Resolv::DNS::SvcParam::DoHPath",
      Resolv::DNS::SvcParam::DoHPath, :new, "/dns-query{?dns}"
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParam::DoHPath.new("/dns-query{?dns}").encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::DoHPath",
      Resolv::DNS::SvcParam::DoHPath, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamDoHPathTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::DoHPath'

  def test_template
    assert_send_type "() -> String",
      Resolv::DNS::SvcParam::DoHPath.new("/dns-query{?dns}"), :template
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      Resolv::DNS::SvcParam::DoHPath.new("/dns-query{?dns}"), :encode, encoder
  end
end

class ResolvDNSSvcParamIPv4HintSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::IPv4Hint)'

  def test_constants
    assert_const_type "Symbol", "Resolv::DNS::SvcParam::IPv4Hint::KeyName"
    assert_const_type "Integer", "Resolv::DNS::SvcParam::IPv4Hint::KeyNumber"
  end

  def test_new
    assert_send_type "(Array[String | Resolv::IPv4]) -> Resolv::DNS::SvcParam::IPv4Hint",
      Resolv::DNS::SvcParam::IPv4Hint, :new, ["192.0.2.1", Resolv::IPv4.create("192.0.2.2")]
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParam::IPv4Hint.new(["192.0.2.1", Resolv::IPv4.create("192.0.2.2")]).encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::IPv4Hint",
      Resolv::DNS::SvcParam::IPv4Hint, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamIPv4HintTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::IPv4Hint'

  def test_addresses
    assert_send_type "() -> Array[Resolv::IPv4]",
      Resolv::DNS::SvcParam::IPv4Hint.new(["192.0.2.1", Resolv::IPv4.create("192.0.2.2")]), :addresses
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      Resolv::DNS::SvcParam::IPv4Hint.new(["192.0.2.1", Resolv::IPv4.create("192.0.2.2")]), :encode, encoder
  end
end

class ResolvDNSSvcParamIPv6HintSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::IPv6Hint)'

  def test_constants
    assert_const_type "Symbol", "Resolv::DNS::SvcParam::IPv6Hint::KeyName"
    assert_const_type "Integer", "Resolv::DNS::SvcParam::IPv6Hint::KeyNumber"
  end

  def test_new
    assert_send_type "(Array[String | Resolv::IPv6]) -> Resolv::DNS::SvcParam::IPv6Hint",
      Resolv::DNS::SvcParam::IPv6Hint, :new, ["2001:db8::1", Resolv::IPv6.create("2001:db8::2")]
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParam::IPv6Hint.new(["2001:db8::1", Resolv::IPv6.create("2001:db8::2")]).encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::IPv6Hint",
      Resolv::DNS::SvcParam::IPv6Hint, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamIPv6HintTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::IPv6Hint'

  def test_addresses
    assert_send_type "() -> Array[Resolv::IPv6]",
      Resolv::DNS::SvcParam::IPv6Hint.new(["2001:db8::1", Resolv::IPv6.create("2001:db8::2")]), :addresses
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      Resolv::DNS::SvcParam::IPv6Hint.new(["2001:db8::1", Resolv::IPv6.create("2001:db8::2")]), :encode, encoder
  end
end

class ResolvDNSSvcParamMandatorySingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::Mandatory)'

  def test_constants
    assert_const_type "Symbol", "Resolv::DNS::SvcParam::Mandatory::KeyName"
    assert_const_type "Integer", "Resolv::DNS::SvcParam::Mandatory::KeyNumber"
  end

  def test_new
    assert_send_type "(Array[Integer]) -> Resolv::DNS::SvcParam::Mandatory",
      Resolv::DNS::SvcParam::Mandatory, :new, [1, 3]
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParam::Mandatory.new([1, 3]).encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::Mandatory",
      Resolv::DNS::SvcParam::Mandatory, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamMandatoryTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::Mandatory'

  def test_keys
    assert_send_type "() -> Array[Integer]",
      Resolv::DNS::SvcParam::Mandatory.new([1, 3]), :keys
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      Resolv::DNS::SvcParam::Mandatory.new([1, 3]), :encode, encoder
  end
end

class ResolvDNSSvcParamNoDefaultALPNSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::NoDefaultALPN)'

  def test_constants
    assert_const_type "Symbol", "Resolv::DNS::SvcParam::NoDefaultALPN::KeyName"
    assert_const_type "Integer", "Resolv::DNS::SvcParam::NoDefaultALPN::KeyNumber"
  end

  def test_new
    assert_send_type "() -> Resolv::DNS::SvcParam::NoDefaultALPN",
      Resolv::DNS::SvcParam::NoDefaultALPN, :new
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParam::NoDefaultALPN.new.encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::NoDefaultALPN",
      Resolv::DNS::SvcParam::NoDefaultALPN, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamNoDefaultALPNTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::NoDefaultALPN'

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      Resolv::DNS::SvcParam::NoDefaultALPN.new, :encode, encoder
  end
end

class ResolvDNSSvcParamPortSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::Port)'

  def test_constants
    assert_const_type "Symbol", "Resolv::DNS::SvcParam::Port::KeyName"
    assert_const_type "Integer", "Resolv::DNS::SvcParam::Port::KeyNumber"
  end

  def test_new
    assert_send_type "(Integer) -> Resolv::DNS::SvcParam::Port",
      Resolv::DNS::SvcParam::Port, :new, 443
  end

  def test_decode
    data = encoded { |msg| Resolv::DNS::SvcParam::Port.new(443).encode(msg) }
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::Port",
      Resolv::DNS::SvcParam::Port, :decode, decoder(data)
  end
end

class ResolvDNSSvcParamPortTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::Port'

  def test_port
    assert_send_type "() -> Integer",
      Resolv::DNS::SvcParam::Port.new(443), :port
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void",
      Resolv::DNS::SvcParam::Port.new(443), :encode, encoder
  end
end

class ResolvDNSSvcParamGenericSingletonTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing 'singleton(::Resolv::DNS::SvcParam::Generic)'

  def test_create
    assert_send_type "(Integer) -> singleton(Resolv::DNS::SvcParam::Generic)",
      Resolv::DNS::SvcParam::Generic, :create, 65280
  end

  def test_new
    assert_send_type "(String) -> Resolv::DNS::SvcParam::Generic",
      Resolv::DNS::SvcParam::Generic.create(65281), :new, "value"
  end

  def test_decode
    assert_send_type "(Resolv::DNS::Message::MessageDecoder) -> Resolv::DNS::SvcParam::Generic",
      Resolv::DNS::SvcParam::Generic.create(65282), :decode, decoder("value")
  end
end

class ResolvDNSSvcParamGenericTest < Test::Unit::TestCase
  include TestHelper
  include ResolvDNSResourceTestHelper
  library 'resolv'
  testing '::Resolv::DNS::SvcParam::Generic'

  def generic
    Resolv::DNS::SvcParam::Generic.create(65283).new("value")
  end

  def test_value
    assert_send_type "() -> String", generic, :value
  end

  def test_encode
    assert_send_type "(Resolv::DNS::Message::MessageEncoder) -> void", generic, :encode, encoder
  end
end
