require_relative "test_helper"
require "socket"
require "openssl"

module OpenSSL::TestUtils
  module_function

  def openssl?(major = nil, minor = nil, fix = nil, patch = 0)
    return false if OpenSSL::OPENSSL_VERSION.include?("LibreSSL")
    return true unless major
    OpenSSL::OPENSSL_VERSION_NUMBER >=
      major * 0x10000000 + minor * 0x100000 + fix * 0x1000 + patch * 0x10
  end
end

class OpenSSLBufferingTestIO
  include OpenSSL::Buffering

  def initialize
    @eof = true
    @rbuffer = +"hello"
  end
end

class OpenSSLBufferingTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Buffering"

  def test_putc
    omit "OpenSSL::Buffering#putc is not available" unless OpenSSL::Buffering.method_defined?(:putc)

    assert_send_type "(String) -> String",
                     OpenSSLBufferingTestIO.new, :putc, "a"
    assert_send_type "(Integer) -> Integer",
                     OpenSSLBufferingTestIO.new, :putc, 97
    assert_send_type "(ToInt) -> ToInt",
                     OpenSSLBufferingTestIO.new, :putc, ToInt.new(97)
  end

  def test_read
    assert_send_type "(nil, nil) -> String?",
                     OpenSSLBufferingTestIO.new, :read, nil, nil
    assert_send_type "(Integer, nil) -> String?",
                     OpenSSLBufferingTestIO.new, :read, 1, nil
  end

  def test_read_nonblock
    assert_send_type "(Integer, nil) -> String",
                     OpenSSLBufferingTestIO.new, :read_nonblock, 1, nil
    assert_send_type "(Integer, exception: false) -> String",
                     OpenSSLBufferingTestIO.new, :read_nonblock, 1, exception: false
    assert_send_type "(Integer, exception: nil) -> String",
                     OpenSSLBufferingTestIO.new, :read_nonblock, 1, exception: nil
  end

  def test_write_nonblock
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "(String) -> Integer",
                       client, :write_nonblock, "a"
      assert_send_type "(String, exception: false) -> Integer",
                       client, :write_nonblock, "a", exception: false
      assert_send_type "(String, exception: nil) -> Integer",
                       client, :write_nonblock, "a", exception: nil
    end
  end

  def test_readline
    assert_send_type "() -> String",
                     OpenSSLBufferingTestIO.new, :readline
    assert_send_type "(String, Integer, chomp: bool) -> String",
                     OpenSSLBufferingTestIO.new, :readline, "l", 2, chomp: true
    assert_send_type "(Integer) -> String",
                     OpenSSLBufferingTestIO.new, :readline, 2
    assert_send_type "(Regexp) -> String",
                     OpenSSLBufferingTestIO.new, :readline, /l/
  end

  def test_readlines
    assert_send_type "() -> Array[String]",
                     OpenSSLBufferingTestIO.new, :readlines
    assert_send_type "(String, Integer, chomp: bool) -> Array[String]",
                     OpenSSLBufferingTestIO.new, :readlines, "l", 2, chomp: true
    assert_send_type "(Integer) -> Array[String]",
                     OpenSSLBufferingTestIO.new, :readlines, 2
    assert_send_type "(Regexp) -> Array[String]",
                     OpenSSLBufferingTestIO.new, :readlines, /l/
  end

  def test_readpartial
    assert_send_type "(Integer, nil) -> String",
                     OpenSSLBufferingTestIO.new, :readpartial, 1, nil
  end

  def test_each
    assert_send_type "() { (String) -> void } -> OpenSSL::Buffering",
                     OpenSSLBufferingTestIO.new, :each do |line| end
    assert_send_type "(String, Integer, chomp: bool) { (String) -> void } -> OpenSSL::Buffering",
                     OpenSSLBufferingTestIO.new, :each, "l", 2, chomp: true do |line| end
    assert_send_type "(Integer) { (String) -> void } -> OpenSSL::Buffering",
                     OpenSSLBufferingTestIO.new, :each, 2 do |line| end
    assert_send_type "(Regexp) -> Enumerator[String, OpenSSL::Buffering]",
                     OpenSSLBufferingTestIO.new, :each, /l/
  end

  def test_each_char
    omit "OpenSSL::Buffering#each_char is not available" unless OpenSSL::Buffering.method_defined?(:each_char)

    assert_send_type "() { (String) -> void } -> OpenSSL::Buffering",
                     OpenSSLBufferingTestIO.new, :each_char do |c| end
    assert_send_type "() -> Enumerator[String, OpenSSL::Buffering]",
                     OpenSSLBufferingTestIO.new, :each_char
  end

  def test_getbyte
    assert_send_type "() -> Integer",
                     OpenSSLBufferingTestIO.new, :getbyte
    io = OpenSSLBufferingTestIO.new
    io.instance_variable_set(:@rbuffer, +"")
    assert_send_type "() -> nil",
                     io, :getbyte
  end

  def test_gets
    assert_send_type "() -> String",
                     OpenSSLBufferingTestIO.new, :gets
    assert_send_type "(String) -> String",
                     OpenSSLBufferingTestIO.new, :gets, "l"
    assert_send_type "(Regexp) -> String",
                     OpenSSLBufferingTestIO.new, :gets, /l/
    assert_send_type "(String, Integer, chomp: bool) -> String",
                     OpenSSLBufferingTestIO.new, :gets, "l", 2, chomp: true
    assert_send_type "(Integer) -> String",
                     OpenSSLBufferingTestIO.new, :gets, 2
    assert_send_type "(nil, nil) -> String",
                     OpenSSLBufferingTestIO.new, :gets, nil, nil

    io = OpenSSLBufferingTestIO.new
    io.instance_variable_set(:@rbuffer, +"")
    assert_send_type "() -> nil",
                     io, :gets
  end

  def test_readbyte
    assert_send_type "() -> Integer",
                     OpenSSLBufferingTestIO.new, :readbyte
  end

  def test_ungetbyte
    omit "OpenSSL::Buffering#ungetbyte is not available" unless OpenSSL::Buffering.method_defined?(:ungetbyte)

    assert_send_type "(Integer) -> nil",
                     OpenSSLBufferingTestIO.new, :ungetbyte, 97
    assert_send_type "(String) -> nil",
                     OpenSSLBufferingTestIO.new, :ungetbyte, "a"
    assert_send_type "(ToStr) -> nil",
                     OpenSSLBufferingTestIO.new, :ungetbyte, ToStr.new("a")
  end

  def test_ungetc
    assert_send_type "(String) -> nil",
                     OpenSSLBufferingTestIO.new, :ungetc, "a"
    assert_send_type "(ToStr) -> nil",
                     OpenSSLBufferingTestIO.new, :ungetc, ToStr.new("a")
    assert_send_type "(Integer) -> nil",
                     OpenSSLBufferingTestIO.new, :ungetc, 97
  end
end

class OpenSSLSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL)"

  def test_Digest
    assert_send_type "(String) -> singleton(::OpenSSL::Digest)",
                     OpenSSL, :Digest, "MD5"
  end

  def test_debug
    assert_send_type "() -> bool",
                     OpenSSL, :debug
  end

  def test_errors
    assert_send_type "() -> Array[String]",
                     OpenSSL, :errors
  end

  def test_fips_mode
    assert_send_type "() -> bool",
                     OpenSSL, :fips_mode
  end

  def test_fixed_length_secure_compare
    assert_send_type "(String, String) -> bool",
                     OpenSSL, :fixed_length_secure_compare, "a", "a"
  end if OpenSSL.respond_to?(:fixed_length_secure_compare)

  def test_secure_compare
    assert_send_type "(String, String) -> bool",
                     OpenSSL, :secure_compare, "a", "a"
  end if OpenSSL.respond_to?(:secure_compare)
end


class OpenSSLASN1SingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::ASN1)"

  %i[
    BMPString
    BitString
    GeneralString
    GraphicString
    IA5String
    ISO64String
    OctetString
    PrintableString
    T61String
    UTF8String
    UniversalString
    VideotexString
  ].each do |type|
    define_method :"test_#{type}" do
      assert_send_type "(String) -> OpenSSL::ASN1::#{type}",
      OpenSSL::ASN1, type, "bang"
      assert_send_type "(String, ::Integer) -> OpenSSL::ASN1::#{type}",
      OpenSSL::ASN1, type, "bang", 2
      assert_send_type "(String, ::Integer, Symbol) -> OpenSSL::ASN1::#{type}",
      OpenSSL::ASN1, type, "bang", 2, :IMPLICIT
    end
  end

  def test_ObjectId
    assert_send_type "(::String) -> OpenSSL::ASN1::ObjectId",
    OpenSSL::ASN1, :ObjectId, "1.2"
    assert_send_type "(::String, ::Integer) -> OpenSSL::ASN1::ObjectId",
    OpenSSL::ASN1, :ObjectId, "1.2", 2
    assert_send_type "(::String, ::Integer, Symbol) -> OpenSSL::ASN1::ObjectId",
    OpenSSL::ASN1, :ObjectId, "1.2", 2, :IMPLICIT
  end

  def test_Boolean
    assert_send_type "(bool) -> OpenSSL::ASN1::Boolean",
    OpenSSL::ASN1, :Boolean, true
    assert_send_type "(bool, ::Integer) -> OpenSSL::ASN1::Boolean",
    OpenSSL::ASN1, :Boolean, true, 2
    assert_send_type "(bool, ::Integer, Symbol) -> OpenSSL::ASN1::Boolean",
    OpenSSL::ASN1, :Boolean, true, 2, :IMPLICIT
  end

  def test_EndOfContent
    assert_send_type "() -> OpenSSL::ASN1::EndOfContent",
    OpenSSL::ASN1, :EndOfContent
  end


  def test_Integer
    assert_send_type "(::Integer) -> OpenSSL::ASN1::Integer",
    OpenSSL::ASN1, :Integer, 2
    assert_send_type "(::Integer, ::Integer) -> OpenSSL::ASN1::Integer",
    OpenSSL::ASN1, :Integer, 2, 2
    assert_send_type "(::Integer, ::Integer, Symbol) -> OpenSSL::ASN1::Integer",
    OpenSSL::ASN1, :Integer, 2, 2, :IMPLICIT
  end

  def test_Enumerated
    assert_send_type "(::Integer) -> OpenSSL::ASN1::Enumerated",
    OpenSSL::ASN1, :Enumerated, 2
    assert_send_type "(::Integer, ::Integer) -> OpenSSL::ASN1::Enumerated",
    OpenSSL::ASN1, :Enumerated, 2, 2
    assert_send_type "(::Integer, ::Integer, Symbol) -> OpenSSL::ASN1::Enumerated",
    OpenSSL::ASN1, :Enumerated, 2, 2, :IMPLICIT
  end

  def test_GeneralizedTime
    assert_send_type "(::Time) -> OpenSSL::ASN1::GeneralizedTime",
    OpenSSL::ASN1, :GeneralizedTime, Time.now
    assert_send_type "(::Time, ::Integer) -> OpenSSL::ASN1::GeneralizedTime",
    OpenSSL::ASN1, :GeneralizedTime, Time.now, 2
    assert_send_type "(::Time, ::Integer, Symbol) -> OpenSSL::ASN1::GeneralizedTime",
    OpenSSL::ASN1, :GeneralizedTime, Time.now, 2, :IMPLICIT
  end

  def test_UTCTime
    assert_send_type "(::Time) -> OpenSSL::ASN1::UTCTime",
    OpenSSL::ASN1, :UTCTime, Time.now
    assert_send_type "(::Time, ::Integer) -> OpenSSL::ASN1::UTCTime",
    OpenSSL::ASN1, :UTCTime, Time.now, 2
    assert_send_type "(::Time, ::Integer, Symbol) -> OpenSSL::ASN1::UTCTime",
    OpenSSL::ASN1, :UTCTime, Time.now, 2, :IMPLICIT
  end

  def test_Null
    assert_send_type "(nil) -> OpenSSL::ASN1::Null",
    OpenSSL::ASN1, :Null, nil
  end

  def test_Sequence
    assert_send_type "(Array[OpenSSL::ASN1::ASN1Data]) -> OpenSSL::ASN1::Sequence",
    OpenSSL::ASN1, :Sequence, [OpenSSL::ASN1::Null(nil)]
    assert_send_type "(Array[OpenSSL::ASN1::ASN1Data], ::Integer) -> OpenSSL::ASN1::Sequence",
    OpenSSL::ASN1, :Sequence, [OpenSSL::ASN1::Null(nil)], 2
    assert_send_type "(Array[OpenSSL::ASN1::ASN1Data], ::Integer, Symbol) -> OpenSSL::ASN1::Sequence",
    OpenSSL::ASN1, :Sequence, [OpenSSL::ASN1::Null(nil)], 2, :IMPLICIT
  end

  def test_Set
    assert_send_type "(Array[OpenSSL::ASN1::ASN1Data]) -> OpenSSL::ASN1::Set",
    OpenSSL::ASN1, :Set, [OpenSSL::ASN1::Null(nil)]
    assert_send_type "(Array[OpenSSL::ASN1::ASN1Data], ::Integer) -> OpenSSL::ASN1::Set",
    OpenSSL::ASN1, :Set, [OpenSSL::ASN1::Null(nil)], 2
    assert_send_type "(Array[OpenSSL::ASN1::ASN1Data], ::Integer, Symbol) -> OpenSSL::ASN1::Set",
    OpenSSL::ASN1, :Set, [OpenSSL::ASN1::Null(nil)], 2, :IMPLICIT
  end

  def test_decode
    der = "\x05\x00".b
    assert_send_type "(String) -> OpenSSL::ASN1::ASN1Data",
    OpenSSL::ASN1, :decode, der
    # assert_send_type "(_ToDer) -> OpenSSL::ASN1::ASN1Data",
    # OpenSSL::ASN1, :decode, Class.new { def to_der; der; end }
  end

  def test_decode_all
    der = "\x05\x00\x05\x00".b
    assert_send_type "(String) -> Array[OpenSSL::ASN1::ASN1Data]",
    OpenSSL::ASN1, :decode_all, der
    # assert_send_type "(_ToDer) -> Array[OpenSSL::ASN1::ASN1Data]",
    # OpenSSL::ASN1, :decode, Class.new { def to_der; der; end }
  end

  def test_traverse
    der = "\x05\x00".b
    assert_send_type(
      "(String) { ([::Integer, ::Integer, ::Integer, ::Integer, bool, Symbol, ::Integer]) -> void } -> void",
      OpenSSL::ASN1, :traverse, der, &proc { }
    )
  end
end

class OpenSSLASN1ASN1DataTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::ASN1::ASN1Data"

  def test_indefinite_length
    assert_send_type "() -> bool",
    OpenSSL::ASN1::ASN1Data.new(2, 2, :UNIVERSAL), :indefinite_length
    assert_send_type "(bool) -> bool",
    OpenSSL::ASN1::ASN1Data.new(2, 2, :UNIVERSAL), :indefinite_length=, true
  end

  def test_tag
    assert_send_type "() -> ::Integer",
    OpenSSL::ASN1::ASN1Data.new(2, 2, :UNIVERSAL), :tag
    assert_send_type "() -> OpenSSL::BN",
    OpenSSL::ASN1::ASN1Data.new(2, OpenSSL::BN.new(2), :UNIVERSAL), :tag
    assert_send_type "(::Integer) -> ::Integer",
    OpenSSL::ASN1::ASN1Data.new(2, 2, :UNIVERSAL), :tag=, 3
    assert_send_type "(OpenSSL::BN) -> OpenSSL::BN",
    OpenSSL::ASN1::ASN1Data.new(2, OpenSSL::BN.new(2), :UNIVERSAL), :tag=, OpenSSL::BN.new(3)
  end

  def test_tag_class
    assert_send_type "() -> Symbol",
    OpenSSL::ASN1::ASN1Data.new(2, 2, :UNIVERSAL), :tag_class
    assert_send_type "(Symbol) -> Symbol",
    OpenSSL::ASN1::ASN1Data.new(2, OpenSSL::BN.new(2), :UNIVERSAL), :tag_class=, :CONTEXT_SPECIFIC
  end

  def test_to_der
    assert_send_type "() -> String",
    OpenSSL::ASN1::ASN1Data.new("2", 2, :UNIVERSAL), :to_der
  end
end

class OpenSSLBNSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::BN)"

  def test_generate_prime
    assert_send_type "(::Integer) -> OpenSSL::BN",
      OpenSSL::BN, :generate_prime, 3
  end

  def test_new
    assert_send_type "(::OpenSSL::BN) -> OpenSSL::BN",
      OpenSSL::BN, :new, OpenSSL::BN.new(3)
  end
end

class OpenSSLBNTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::BN"

  def test_mod_inverse
    assert_send_type "(OpenSSL::BN) -> OpenSSL::BN",
                     OpenSSL::BN.new(3), :mod_inverse, OpenSSL::BN.new(5)
    assert_send_type "(Integer) -> OpenSSL::BN",
                     OpenSSL::BN.new(3), :mod_inverse, 5
  end

  def test_lshift
    assert_send_type "(Integer) -> OpenSSL::BN",
                     OpenSSL::BN.new(3), :<<, 1
    assert_send_type "(_ToInt) -> OpenSSL::BN",
                     OpenSSL::BN.new(3), :<<, ToInt.new(1)
  end

  def test_rshift
    assert_send_type "(Integer) -> OpenSSL::BN",
                     OpenSSL::BN.new(3), :>>, 1
    assert_send_type "(_ToInt) -> OpenSSL::BN",
                     OpenSSL::BN.new(3), :>>, ToInt.new(1)
  end

  def test_CONSTTIME
    assert_const_type "Integer", "OpenSSL::BN::CONSTTIME"
  end

  def test_abs
    assert_send_type "() -> OpenSSL::BN",
                     OpenSSL::BN.new(-3), :abs
    assert_send_type "() -> OpenSSL::BN",
                     OpenSSL::BN.new(3), :abs
  end

  def test_get_flags
    with_int(OpenSSL::BN::CONSTTIME) do |flags|
      assert_send_type "(int) -> Integer",
                       OpenSSL::BN.new(3), :get_flags, flags
    end
  end

  def test_mod_sqrt
    assert_send_type "(OpenSSL::BN) -> OpenSSL::BN",
                     OpenSSL::BN.new(4), :mod_sqrt, OpenSSL::BN.new(7)
    assert_send_type "(Integer) -> OpenSSL::BN",
                     OpenSSL::BN.new(4), :mod_sqrt, 7
  end

  def test_set_flags
    with_int(OpenSSL::BN::CONSTTIME) do |flags|
      assert_send_type "(int) -> nil",
                       OpenSSL::BN.new(3), :set_flags, flags
    end
  end
end

class OpenSSLIntegerTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::Integer"

  def test_to_bn
    assert_send_type "() -> OpenSSL::BN",
                     3, :to_bn
  end
end

class OpenSSLCipherSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::Cipher)"

  def test_ciphers
    assert_send_type "() -> Array[String]",
      OpenSSL::Cipher, :ciphers

  end
end


class OpenSSLCipherTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Cipher"

  def test_final_auth_tag_error
    omit "OpenSSL::Cipher::AuthTagError is not available" unless OpenSSL::Cipher.const_defined?(:AuthTagError)

    cipher = OpenSSL::Cipher.new("aes-128-gcm").decrypt
    cipher.key = "k" * 16
    cipher.iv = "i" * 12
    cipher.auth_tag = "t" * 16
    cipher.update("data")
    assert_send_type_error "() -> String", OpenSSL::Cipher::AuthTagError,
      cipher, :final
  end

  def test_ccm_data_len=
    cipher = OpenSSL::Cipher.new("aes-128-ccm").encrypt
    cipher.auth_tag_len = 16
    cipher.key = "k" * 16
    cipher.iv = "i" * 7
    with_int(5) do |len|
      assert_send_type "(int) -> int",
                       cipher, :ccm_data_len=, len
    end
  end

  def test_encrypt_decrypt
    key = ["2b7e151628aed2a6abf7158809cf4f3c"].pack("H*")
    iv =  ["000102030405060708090a0b0c0d0e0f"].pack("H*")
    pt =  ["6bc1bee22e409f96e93d7e117393172a" \
           "ae2d8a571e03ac9c9eb76fac45af8e51"].pack("H*")
    ct =  ["7649abac8119b246cee98e9b12e9197d" \
           "5086cb9b507219ee95db113a917678b2"].pack("H*")
    cipher = new_encryptor("aes-128-cbc", key: key, iv: iv, padding: 0)
    assert_send_type "(String) -> String",
      cipher, :update, pt
    assert_send_type "() -> String",
      cipher, :final
    cipher = new_decryptor("aes-128-cbc", key: key, iv: iv, padding: 0)
    assert_send_type "(String) -> String",
      cipher, :update, ct
    assert_send_type "() -> String",
      cipher, :final
  end

  def test_aes_gcm
    # RFC 3610 Section 8, Test Case 1
    key = ["feffe9928665731c6d6a8f9467308308"].pack("H*")
    iv =  ["cafebabefacedbaddecaf888"].pack("H*")
    aad = ["feedfacedeadbeeffeedfacedeadbeef" \
           "abaddad2"].pack("H*")
    pt =  ["d9313225f88406e5a55909c5aff5269a" \
           "86a7a9531534f7da2e4c303d8a318a72" \
           "1c3c0c95956809532fcf0e2449a6b525" \
           "b16aedf5aa0de657ba637b39"].pack("H*")
    ct =  ["42831ec2217774244b7221b784d0d49c" \
           "e3aa212f2c02a4e035c17e2329aca12e" \
           "21d514b25466931c7d8f6a5aac84aa05" \
           "1ba30b396a0aac973d58e091"].pack("H*")
    tag = ["5bc94fbc3221a5db94fae95ae7121a47"].pack("H*")


    cipher = new_encryptor("aes-128-gcm", key: key, iv: iv, auth_data: aad)
    assert_send_type "(String) -> String",
      cipher, :update, pt
    assert_send_type "() -> String",
      cipher, :final
    assert_send_type "() -> String",
      cipher, :auth_tag
    assert_send_type "(Integer) -> String",
      cipher, :auth_tag, 8
      cipher = new_decryptor("aes-128-gcm", key: key, iv: iv, auth_tag: tag, auth_data: aad)
    assert_send_type "(String) -> String",
      cipher, :update, ct
    assert_send_type "() -> String",
      cipher, :final
  end

  def test_funcs
    cipher = new_encryptor("aes-128-cbc")
    assert_send_type "() -> String",
      cipher, :name
    assert_send_type "() -> String",
      cipher, :random_key
    assert_send_type "() -> String",
      cipher, :random_iv
    assert_send_type "() -> OpenSSL::Cipher",
      cipher, :reset
  end

  private

  def new_encryptor(algo, **kwargs)
    OpenSSL::Cipher.new(algo).tap do |cipher|
      assert_send_type "() -> OpenSSL::Cipher",
        cipher, :encrypt
      kwargs.each do|k, v|
        assert_send_type "(#{v.class}) -> #{v.class}",
          cipher, :"#{k}=", v
      end
    end
  end

  def new_decryptor(algo, **kwargs)
    OpenSSL::Cipher.new(algo).tap do |cipher|
      assert_send_type "() -> OpenSSL::Cipher",
        cipher, :decrypt
      kwargs.each do |k, v|
        assert_send_type "(#{v.class}) -> #{v.class}",
          cipher, :"#{k}=", v
      end
    end
  end
end

class OpenSSLConfigSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::Config)"

  def test_load
    assert_send_type "() -> OpenSSL::Config",
      OpenSSL::Config, :load
    assert_send_type "(String) -> OpenSSL::Config",
      OpenSSL::Config, :load, OpenSSL::Config::DEFAULT_CONFIG_FILE
  end

  def test_parse
    assert_send_type "(String) -> OpenSSL::Config",
      OpenSSL::Config, :parse, File.read(OpenSSL::Config::DEFAULT_CONFIG_FILE)

  end

  def test_parse_config
    assert_send_type "(File) -> Hash[String, Hash[String, String]]",
      OpenSSL::Config, :parse_config, File.open(OpenSSL::Config::DEFAULT_CONFIG_FILE)

  end
end

class OpenSSLConfigTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Config"

  def test_sections
    assert_send_type "() -> Array[String]",
      config, :sections
  end

  def test_lookup_and_set
    assert_send_type "(String) -> untyped",
      config, :[], "default"
    assert_send_type "(String, String) -> String",
      config, :get_value, "default", "oid_section"
  end

  def test_each
    assert_send_type(
      "() { ([String, String, String]) -> void } -> OpenSSL::Config",
      config, :each, &proc { }
    )
  end

  private

  def config
    OpenSSL::Config.load(OpenSSL::Config::DEFAULT_CONFIG_FILE)
  end
end

class OpenSSLDigestSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::Digest)"

  def test_digest
    assert_send_type "(String, String) -> String",
      OpenSSL::Digest, :digest, "SHA256", "abc"
  end

  def test_digests
    assert_send_type "() -> Array[String]",
      OpenSSL::Digest, :digests
  end
end

class OpenSSLDigestTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Digest"

  def test_block_length
    assert_send_type "() -> Integer",
      digest, :block_length
  end

  def test_digest_length
    assert_send_type "() -> Integer",
      digest, :digest_length
  end

  def test_name
    assert_send_type "() -> String",
      digest, :name
  end

  def test_reset
    assert_send_type "() -> OpenSSL::Digest",
      digest, :reset
  end

  def test_squeeze
    omit "OpenSSL::Digest#squeeze is not available" unless OpenSSL::Digest.method_defined?(:squeeze)
    omit "OpenSSL::Digest#squeeze requires OpenSSL 3.3" unless OpenSSL::TestUtils.openssl?(3, 3, 0)

    assert_send_type "(Integer) -> String",
      OpenSSL::Digest.new("SHAKE256"), :squeeze, 32
    assert_send_type "(ToInt) -> String",
      OpenSSL::Digest.new("SHAKE256"), :squeeze, ToInt.new(32)
  end

  def test_update
    assert_send_type "(String) -> OpenSSL::Digest",
      digest, :update, "cde"
    assert_send_type "(ToStr) -> OpenSSL::Digest",
      digest, :update, ToStr.new("cde")
  end

  private

  def digest
    OpenSSL::Digest.new("sha256")
  end
end

class OpenSSLEngineSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::Engine)"

  def test_by_id
    assert_send_type "(String) -> OpenSSL::Engine",
      OpenSSL::Engine, :by_id, "openssl"
  end

  def test_engines
    assert_send_type "() -> Array[OpenSSL::Engine]",
      OpenSSL::Engine, :engines
  end
end if defined?(OpenSSL::Engine)

class OpenSSLEngineTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Engine"

  def test_cipher
    assert_send_type "(String) -> OpenSSL::Cipher",
      engine, :cipher, "RC4"
  end

  def test_digest
    assert_send_type "(String) -> OpenSSL::Digest",
      engine, :digest, "SHA1"
  end

  private

  def engine
    OpenSSL::Engine.by_id("openssl")
  end
end if defined?(OpenSSL::Engine)

class OpenSSLHMACSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::HMAC)"

  def test_digest
    assert_send_type "(String, String, String) -> String",
      OpenSSL::HMAC, :digest, "SHA256", "key", "data"
  end

  def test_hexdigest
    assert_send_type "(String, String, String) -> String",
      OpenSSL::HMAC, :hexdigest, "SHA256", "key", "data"
  end

  def test_base64digest
    assert_send_type "(String, String, String) -> String",
      OpenSSL::HMAC, :base64digest, "SHA256", "key", "data"
  end
end

class OpenSSLHMACTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::HMAC"

  def test_digest
    assert_send_type "() -> String",
      hmac, :digest
  end

  def test_hexdigest
    assert_send_type "() -> String",
      hmac, :hexdigest
  end

  def test_base64digest
    assert_send_type "() -> String",
      hmac, :base64digest
  end

  def test_reset
    assert_send_type "() -> OpenSSL::HMAC",
      hmac, :reset
  end

  def test_update
    assert_send_type "(String) -> OpenSSL::HMAC",
      hmac, :update, "cde"
  end

  private

  def hmac
    digest = OpenSSL::Digest.new('SHA256')
    OpenSSL::HMAC.new("key", digest)
  end
end

module OpenSSLHPKETestHelper
  def setup
    super
    omit "OpenSSL::HPKE is not available" unless defined?(OpenSSL::HPKE)
  end

  def suite
    OpenSSL::HPKE::Suite.new("X25519", "hkdf-sha256", "aes-128-gcm")
  end

  def pkey
    @pkey ||= OpenSSL::HPKE.keygen(suite)
  end

  def sender
    @sender ||= OpenSSL::HPKE::Context::Sender.new(suite)
  end

  def receiver
    @receiver ||= OpenSSL::HPKE::Context::Receiver.new(suite)
  end

  def establish
    enc = sender.encap(pkey.raw_public_key, "info")
    receiver.decap(enc, pkey, "info")
  end
end

class OpenSSLHPKESingletonTest < Test::Unit::TestCase
  include TestHelper
  include OpenSSLHPKETestHelper
  library "openssl"
  testing "singleton(::OpenSSL::HPKE)"

  def test_keygen
    assert_send_type "(OpenSSL::HPKE::Suite) -> OpenSSL::PKey::PKey",
      OpenSSL::HPKE, :keygen, suite
  end
end

class OpenSSLHPKESuiteSingletonTest < Test::Unit::TestCase
  include TestHelper
  include OpenSSLHPKETestHelper
  library "openssl"
  testing "singleton(::OpenSSL::HPKE::Suite)"

  def test_new
    assert_send_type "(String, String, String) -> OpenSSL::HPKE::Suite",
      OpenSSL::HPKE::Suite, :new, "X25519", "hkdf-sha256", "aes-128-gcm"
    assert_send_type "(Integer, Integer, Integer) -> OpenSSL::HPKE::Suite",
      OpenSSL::HPKE::Suite, :new, 0x0020, 0x0001, 0x0001
  end
end

class OpenSSLHPKESuiteTest < Test::Unit::TestCase
  include TestHelper
  include OpenSSLHPKETestHelper
  library "openssl"
  testing "::OpenSSL::HPKE::Suite"

  def test_aead_id
    assert_send_type "() -> Integer",
      suite, :aead_id
  end

  def test_kdf_id
    assert_send_type "() -> Integer",
      suite, :kdf_id
  end

  def test_kem_id
    assert_send_type "() -> Integer",
      suite, :kem_id
  end
end

class OpenSSLHPKEContextSenderTest < Test::Unit::TestCase
  include TestHelper
  include OpenSSLHPKETestHelper
  library "openssl"
  testing "::OpenSSL::HPKE::Context::Sender"

  def test_encap
    assert_send_type "(String, String) -> String",
      sender, :encap, pkey.raw_public_key, "info"
    assert_send_type "(ToStr, ToStr) -> String",
      OpenSSL::HPKE::Context::Sender.new(suite), :encap, ToStr.new(pkey.raw_public_key), ToStr.new("info")
  end

  def test_export
    establish
    assert_send_type "(Integer, String) -> String",
      sender, :export, 32, "label"
    assert_send_type "(ToInt, ToStr) -> String",
      sender, :export, ToInt.new(32), ToStr.new("label")
  end

  def test_seal
    establish
    assert_send_type "(String, String) -> String",
      sender, :seal, "aad", "plaintext"
    assert_send_type "(ToStr, ToStr) -> String",
      sender, :seal, ToStr.new("aad"), ToStr.new("plaintext")
  end
end

class OpenSSLHPKEContextReceiverTest < Test::Unit::TestCase
  include TestHelper
  include OpenSSLHPKETestHelper
  library "openssl"
  testing "::OpenSSL::HPKE::Context::Receiver"

  def test_decap
    enc = sender.encap(pkey.raw_public_key, "info")
    assert_send_type "(String, OpenSSL::PKey::PKey, String) -> true",
      receiver, :decap, enc, pkey, "info"
    assert_send_type "(ToStr, OpenSSL::PKey::PKey, ToStr) -> true",
      OpenSSL::HPKE::Context::Receiver.new(suite), :decap, ToStr.new(enc), pkey, ToStr.new("info")
  end

  def test_export
    establish
    assert_send_type "(Integer, String) -> String",
      receiver, :export, 32, "label"
    assert_send_type "(ToInt, ToStr) -> String",
      receiver, :export, ToInt.new(32), ToStr.new("label")
  end

  def test_open
    establish
    ciphertext = sender.seal("aad", "plaintext")
    assert_send_type "(String, String) -> String",
      receiver, :open, "aad", ciphertext
    assert_send_type "(ToStr, ToStr) -> String",
      receiver, :open, ToStr.new("aad"), ToStr.new(sender.seal("aad", "plaintext"))
  end
end

class OpenSSLKDFSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::KDF)"

  def test_hkdf
    hash = "sha256"
    ikm = "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b"
    salt = "000102030405060708090a0b0c"
    info = "f0f1f2f3f4f5f6f7f8f9"
    l = 42
    assert_send_type "(String, salt: String, info: String, length: Integer, hash: String) -> String",
      OpenSSL::KDF, :hkdf, ikm, salt: salt, info: info, length: l, hash: hash
    assert_send_type "(ToStr, salt: ToStr, info: ToStr, length: ToInt, hash: ToStr) -> String",
      OpenSSL::KDF, :hkdf, ToStr.new(ikm), salt: ToStr.new(salt), info: ToStr.new(info), length: ToInt.new(l), hash: ToStr.new(hash)
  end

  def test_pbkdf2_hmac
    p ="password"
    s = "salt"
    c = 1
    dk_len = 20

    assert_send_type "(String, salt: String, iterations: Integer, length: Integer, hash: String) -> String",
      OpenSSL::KDF, :pbkdf2_hmac, p, salt: s, iterations: c, length: dk_len, hash: "sha1"
    assert_send_type "(String, salt: String, iterations: Integer, length: Integer, hash: OpenSSL::Digest) -> String",
      OpenSSL::KDF, :pbkdf2_hmac, p, salt: s, iterations: c, length: dk_len, hash: OpenSSL::Digest::SHA1.new
    assert_send_type "(ToStr, salt: ToStr, iterations: ToInt, length: ToInt, hash: ToStr) -> String",
      OpenSSL::KDF, :pbkdf2_hmac, ToStr.new(p), salt: ToStr.new(s), iterations: ToInt.new(c), length: ToInt.new(dk_len), hash: ToStr.new("sha1")
  end

  def test_scrypt
    pass = ""
    salt = ""
    n = 16
    r = 1
    p = 1
    dklen = 64

    assert_send_type "(String, salt: String, N: Integer, r: Integer, p: Integer, length: Integer) -> String",
      OpenSSL::KDF, :scrypt, pass, salt: salt, N: n, r: r, p: p, length: dklen
    assert_send_type "(ToStr, salt: ToStr, N: ToInt, r: ToInt, p: ToInt, length: ToInt) -> String",
      OpenSSL::KDF, :scrypt, ToStr.new(pass), salt: ToStr.new(salt), N: ToInt.new(n), r: ToInt.new(r), p: ToInt.new(p), length: ToInt.new(dklen)
  end
end

class OpenSSLNetscapePKITest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Netscape::SPKI"

  def test_sign
    key = OpenSSL::PKey::RSA.new 2048
    spki = OpenSSL::Netscape::SPKI.new

    assert_send_type "(String) -> String",
      spki, :challenge=, "RandomChallenge"
    assert_send_type "(OpenSSL::PKey::PKey) -> OpenSSL::PKey::PKey",
      spki, :public_key=, key.public_key
    assert_send_type "(OpenSSL::PKey::PKey, OpenSSL::Digest) -> OpenSSL::Netscape::SPKI",
      spki, :sign, key, OpenSSL::Digest::SHA256.new
    assert_send_type "() -> String",
      spki, :to_der
    assert_send_type "() -> String",
      spki, :to_pem
    assert_send_type "() -> String",
      spki, :challenge
    assert_send_type "() -> OpenSSL::PKey::PKey",
      spki, :public_key
    assert_send_type "(OpenSSL::PKey::PKey) -> bool",
      spki, :verify, key

  end
end

class OpenSSLOCSPBasicResponsePKITest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::OCSP::BasicResponse"

  def test_add_nonce
    assert_send_type "(String) -> OpenSSL::OCSP::BasicResponse",
      basic_response, :add_nonce, "NONCE"
  end

  def test_add_status
    certificate_id = OpenSSL::OCSP::CertificateId.new(OpenSSLSSLFixtures.cert, OpenSSLSSLFixtures.cert)
    good = OpenSSL::OCSP::V_CERTSTATUS_GOOD

    assert_send_type "(OpenSSL::OCSP::CertificateId, Integer, nil, nil, Time, nil, nil) -> OpenSSL::OCSP::BasicResponse",
      basic_response, :add_status, certificate_id, good, nil, nil, Time.now, nil, nil
    assert_send_type "(OpenSSL::OCSP::CertificateId, Integer, Integer, Integer, Integer, Integer, Array[OpenSSL::X509::Extension]) -> OpenSSL::OCSP::BasicResponse",
      basic_response, :add_status, certificate_id, good, 0, 0, -60, 60, []

    refute_send_type "(OpenSSL::OCSP::CertificateId, Integer, nil, nil) -> untyped",
      basic_response, :add_status, certificate_id, good, nil, nil
    refute_send_type "(OpenSSL::OCSP::CertificateId, Integer, nil, nil, nil, nil, nil) -> untyped",
      basic_response, :add_status, certificate_id, good, nil, nil, nil, nil, nil
  end

  private

  def basic_response
    OpenSSL::OCSP::BasicResponse.new
  end
end

class OpenSSLOCSPResponseSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::OCSP::Response)"

  def test_create
    assert_send_type "(Integer, nil) -> OpenSSL::OCSP::Response",
      OpenSSL::OCSP::Response, :create, OpenSSL::OCSP::RESPONSE_STATUS_TRYLATER, nil
    basic_response = OpenSSL::OCSP::BasicResponse.new.sign(OpenSSLSSLFixtures.cert, OpenSSLSSLFixtures.key)
    assert_send_type "(Integer, OpenSSL::OCSP::BasicResponse) -> OpenSSL::OCSP::Response",
      OpenSSL::OCSP::Response, :create, OpenSSL::OCSP::RESPONSE_STATUS_SUCCESSFUL, basic_response

    refute_send_type "(Integer) -> untyped",
      OpenSSL::OCSP::Response, :create, OpenSSL::OCSP::RESPONSE_STATUS_TRYLATER
  end
end

class OpenSSLX509ExtensionFactoryTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::ExtensionFactory"

  def test_create_extension
    factory = OpenSSL::X509::ExtensionFactory.new

    assert_send_type "(String, String) -> OpenSSL::X509::Extension",
      factory, :create_extension, "basicConstraints", "CA:TRUE"
    assert_send_type "(String, String, bool) -> OpenSSL::X509::Extension",
      factory, :create_extension, "basicConstraints", "CA:TRUE", true
    assert_send_type "(String) -> OpenSSL::X509::Extension",
      factory, :create_extension, "basicConstraints = critical, CA:TRUE"
    assert_send_type "([String, String, bool]) -> OpenSSL::X509::Extension",
      factory, :create_extension, ["basicConstraints", "CA:TRUE", true]
    assert_send_type "(Hash[String, String | bool]) -> OpenSSL::X509::Extension",
      factory, :create_extension, { "oid" => "basicConstraints", "value" => "CA:TRUE", "critical" => true }
  end
end

class OpenSSLPKeySingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::PKey)"

  def test_read
    assert_send_type "(String) -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :read, pem
    rd, wr = IO.pipe
    begin
      Thread.start { wr.write(pem) ; wr.close }
      assert_send_type "(IO) -> OpenSSL::PKey::PKey",
        OpenSSL::PKey, :read, rd
    ensure
      rd.close
    end
  end

  def test_generate_key
    assert_send_type "(String) -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :generate_key, "ED25519"
    assert_send_type "(String, Hash[String, String]) -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :generate_key, "EC", { "ec_paramgen_curve" => "P-256" }
    assert_send_type "(OpenSSL::PKey::PKey) -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :generate_key, OpenSSL::PKey.generate_parameters("EC", "ec_paramgen_curve" => "P-256")
  end

  def test_generate_parameters
    assert_send_type "(String, Hash[String, String]) -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :generate_parameters, "EC", { "ec_paramgen_curve" => "P-256" }
    assert_send_type "(String, Hash[Symbol, Integer]) { (*untyped) -> void } -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :generate_parameters, "DSA", { dsa_paramgen_bits: 1024 } do end
  end

  def test_new_raw_private_key
    assert_send_type "(String, String) -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :new_raw_private_key, "ED25519", OpenSSL::PKey.generate_key("ED25519").raw_private_key
  end

  def test_new_raw_public_key
    assert_send_type "(String, String) -> OpenSSL::PKey::PKey",
      OpenSSL::PKey, :new_raw_public_key, "ED25519", OpenSSL::PKey.generate_key("ED25519").raw_public_key
  end

  private

  def pem
    OpenSSL::PKey::RSA.new(2048).to_pem
  end
end

class OpenSSLPKeyPKeyTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::PKey::PKey"

  def test_compare?
    key = OpenSSL::PKey.generate_key("ED25519")
    assert_send_type "(OpenSSL::PKey::PKey) -> bool",
      key, :compare?, OpenSSL::PKey.read(key.public_to_pem)
  end

  def test_decapsulate
    omit "OpenSSL::PKey::PKey#decapsulate is not available" unless OpenSSL::PKey::PKey.method_defined?(:decapsulate)
    omit "X25519 KEM requires OpenSSL 3.2" unless OpenSSL::TestUtils.openssl?(3, 2, 0)

    key = OpenSSL::PKey.generate_key("X25519")
    ciphertext, _ = key.encapsulate
    assert_send_type "(String) -> String",
      key, :decapsulate, ciphertext
    assert_send_type "(ToStr) -> String",
      key, :decapsulate, ToStr.new(ciphertext)
  end

  def test_decrypt
    key = OpenSSL::PKey::RSA.new(2048)
    assert_send_type "(String) -> String",
      key, :decrypt, key.encrypt("data")
    assert_send_type "(String, Hash[Symbol, String]) -> String",
      key, :decrypt, key.encrypt("data", "rsa_padding_mode" => "oaep"), { rsa_padding_mode: "oaep" }
  end

  def test_derive
    key = OpenSSL::PKey.generate_key("X25519")
    peer = OpenSSL::PKey.read(OpenSSL::PKey.generate_key("X25519").public_to_pem)
    assert_send_type "(OpenSSL::PKey::PKey) -> String",
      key, :derive, peer
  end

  def test_encapsulate
    omit "OpenSSL::PKey::PKey#encapsulate is not available" unless OpenSSL::PKey::PKey.method_defined?(:encapsulate)
    omit "X25519 KEM requires OpenSSL 3.2" unless OpenSSL::TestUtils.openssl?(3, 2, 0)

    assert_send_type "() -> [String, String]",
      OpenSSL::PKey.generate_key("X25519"), :encapsulate
  end

  def test_encrypt
    key = OpenSSL::PKey::RSA.new(2048)
    assert_send_type "(String) -> String",
      key, :encrypt, "data"
    assert_send_type "(String, Hash[String, String]) -> String",
      key, :encrypt, "data", { "rsa_padding_mode" => "oaep" }
  end

  def test_get_param
    omit "OpenSSL::PKey::PKey#get_param is not available" unless OpenSSL::PKey::PKey.method_defined?(:get_param)

    assert_send_type "(String) -> OpenSSL::BN",
      OpenSSL::PKey::RSA.new(2048), :get_param, "n"
    assert_send_type "(ToStr) -> OpenSSL::BN",
      OpenSSL::PKey::RSA.new(2048), :get_param, ToStr.new("n")
    assert_send_type "(String) -> String",
      OpenSSL::PKey.generate_key("EC", ec_paramgen_curve: "prime256v1"), :get_param, "group"
  end

  def test_raw_private_key
    assert_send_type "() -> String",
      OpenSSL::PKey.generate_key("ED25519"), :raw_private_key
  end

  def test_raw_public_key
    assert_send_type "() -> String",
      OpenSSL::PKey.generate_key("ED25519"), :raw_public_key
  end

  def test_sign
    assert_send_type "(nil, String) -> String",
      OpenSSL::PKey.generate_key("ED25519"), :sign, nil, "data"
    key = OpenSSL::PKey::RSA.new(2048)
    assert_send_type "(String, String) -> String",
      key, :sign, "SHA256", "data"
    assert_send_type "(OpenSSL::Digest, String, Hash[String, String | Integer]) -> String",
      key, :sign, OpenSSL::Digest.new("SHA256"), "data", { "rsa_padding_mode" => "pss", "rsa_pss_saltlen" => 20 }
  end

  def test_sign_raw
    key = OpenSSL::PKey::RSA.new(2048)
    assert_send_type "(String, String) -> String",
      key, :sign_raw, "SHA256", OpenSSL::Digest.digest("SHA256", "data")
    assert_send_type "(nil, String, Hash[String, String]) -> String",
      key, :sign_raw, nil, "data", { "rsa_padding_mode" => "pkcs1" }
  end

  def test_to_text
    assert_send_type "() -> String",
      OpenSSL::PKey.generate_key("ED25519"), :to_text
  end

  def test_verify
    key = OpenSSL::PKey.generate_key("ED25519")
    assert_send_type "(nil, String, String) -> bool",
      key, :verify, nil, key.sign(nil, "data"), "data"
    rsa = OpenSSL::PKey::RSA.new(2048)
    assert_send_type "(String, String, String, Hash[Symbol, String]) -> bool",
      rsa, :verify, "SHA256", rsa.sign("SHA256", "data", rsa_padding_mode: "pss"), "data", { rsa_padding_mode: "pss" }
  end

  def test_verify_raw
    key = OpenSSL::PKey::RSA.new(2048)
    digest = OpenSSL::Digest.digest("SHA256", "data")
    assert_send_type "(OpenSSL::Digest, String, String) -> bool",
      key, :verify_raw, OpenSSL::Digest.new("SHA256"), key.sign_raw("SHA256", digest), digest
  end

  def test_verify_recover
    key = OpenSSL::PKey::RSA.new(2048)
    digest = OpenSSL::Digest.digest("SHA256", "data")
    assert_send_type "(String, String) -> String",
      key, :verify_recover, "SHA256", key.sign_raw("SHA256", digest)
    assert_send_type "(nil, String, Hash[String, String]) -> String",
      key, :verify_recover, nil, key.sign_raw(nil, "data"), { "rsa_padding_mode" => "pkcs1" }
  end
end



class OpenSSLDHTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::PKey::DH"

  def test_compute_key
    assert_send_type "(Integer) -> String",
      pkey, :compute_key, 2
  end

  def test_export
    assert_send_type "() -> String",
      pkey, :export
  end

  def test_params
    assert_send_type "() -> Hash[String, OpenSSL::BN?]",
      pkey, :params
  end

  def test_priv_key
    assert_send_type "() -> OpenSSL::BN",
      pkey, :priv_key
  end

  def test_pub_key
    assert_send_type "() -> OpenSSL::BN",
      pkey, :pub_key
  end

  def test_public_key
    assert_send_type "() -> OpenSSL::PKey::DH",
      pkey, :public_key
  end

  def test_set_key
    return if OpenSSL::TestUtils.openssl?(3, 0, 0)
    assert_send_type "(Integer, nil) -> OpenSSL::PKey::DH",
      pkey, :set_key, 123, nil
    assert_send_type "(Integer, Integer) -> OpenSSL::PKey::DH",
      pkey, :set_key, 123, 123
  end

  private

  def pkey
    OpenSSL::PKey::DH.new(512)
  end
end

class OpenSSLDSATest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::PKey::DSA"

  def test_export
    assert_send_type "() -> String",
      pkey, :export
    assert_send_type "(String, String) -> String",
      pkey, :export, "AES-128-CBC", "pass"
  end

  def test_g
    assert_send_type "() -> OpenSSL::BN?",
      pkey, :g
  end

  def test_p
    assert_send_type "() -> OpenSSL::BN?",
      pkey, :p
  end

  def test_q
    assert_send_type "() -> OpenSSL::BN?",
      pkey, :q
  end

  def test_params
    assert_send_type "() -> Hash[String, OpenSSL::BN]",
      pkey, :params
  end

  def test_priv_key
    assert_send_type "() -> OpenSSL::BN",
      pkey, :priv_key
  end

  def test_pub_key
    assert_send_type "() -> OpenSSL::BN",
      pkey, :pub_key
  end

  def test_public_key
    assert_send_type "() -> OpenSSL::PKey::DSA",
      pkey, :public_key
  end

  def test_set_key
    return if OpenSSL::TestUtils.openssl?(3, 0, 0)
    assert_send_type "(Integer, nil) -> OpenSSL::PKey::DSA",
      pkey, :set_key, 123, nil
    assert_send_type "(Integer, Integer) -> OpenSSL::PKey::DSA",
      pkey, :set_key, 123, 123
  end

  def test_syssign_sysbverify
    doc = "Sign me"
    digest = OpenSSL::Digest::SHA1.digest(doc)
    sig = assert_send_type "(String) -> String",
      pkey, :syssign, digest
    assert_send_type "(String, String) -> bool",
      pkey, :sysverify, digest, sig
  end

  private

  def pkey
    OpenSSL::PKey::DSA.new(1024)
  end
end

class OpenSSLECSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::PKey::EC)"

  def test_builtin_curves
    assert_send_type "() -> Array[[String, String]]",
      OpenSSL::PKey::EC, :builtin_curves
  end

  def test_generate
    assert_send_type "(String) -> OpenSSL::PKey::EC",
      OpenSSL::PKey::EC, :generate, "prime256v1"
  end
end

class OpenSSLECTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::PKey::EC"

  def test_dh_compute_key
    assert_send_type(
      "(OpenSSL::PKey::EC::Point) -> String",
      pkey, :dh_compute_key, OpenSSL::PKey::EC.generate("prime256v1").public_key
    )
  end

  def test_dsa_sign_verify_asn1
    key = OpenSSL::PKey::EC.new("prime256v1")
    size = key.group.order.num_bits / 8 + 1
    dgst = (1..size).to_a.pack('C*')
    sig = assert_send_type "(String) -> String",
      pkey, :dsa_sign_asn1, dgst
    assert_send_type "(String, String) -> bool",
      pkey, :dsa_verify_asn1, dgst + "garbage", sig
  end

  def test_group
    assert_send_type "() -> OpenSSL::PKey::EC::Group",
      pkey, :group
  end

  def test_private_key
    ec = OpenSSL::PKey::EC.new("prime256v1")
    assert_send_type "() -> nil",
      ec, :private_key
    return if OpenSSL::TestUtils.openssl?(3, 0, 0)
    assert_send_type "() -> OpenSSL::PKey::EC",
      ec, :generate_key!
    assert_send_type "() -> OpenSSL::BN",
      ec, :private_key
  end

  def test_public_key
    ec = OpenSSL::PKey::EC.new("prime256v1")
    assert_send_type "() -> nil",
      ec, :public_key
    return if OpenSSL::TestUtils.openssl?(3, 0, 0)
    assert_send_type "() -> OpenSSL::PKey::EC",
      ec, :generate_key!
    assert_send_type "() -> OpenSSL::PKey::EC::Point",
      ec, :public_key
  end

  private

  def pkey
    OpenSSL::PKey::EC.generate("prime256v1")
  end
end

class OpenSSLRSATest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::PKey::RSA"

  def test_oid
    assert_send_type "() -> String",
      pkey, :oid
  end if OpenSSL::PKey::RSA.method_defined?(:oid)

  def test_private_to_der
    assert_send_type "() -> String",
      pkey, :private_to_der
  end if OpenSSL::PKey::RSA.method_defined?(:private_to_der)

  def test_private_to_pem
    assert_send_type "() -> String",
      pkey, :private_to_pem
  end if OpenSSL::PKey::RSA.method_defined?(:private_to_pem)

  def test_public_to_der
    assert_send_type "() -> String",
      pkey, :public_to_der
  end if OpenSSL::PKey::RSA.method_defined?(:public_to_der)

  def test_public_to_pem
    assert_send_type "() -> String",
      pkey, :public_to_pem
  end if OpenSSL::PKey::RSA.method_defined?(:public_to_pem)

  def test_sign_and_verify
    data = 'Sign me!'
    digest = OpenSSL::Digest::SHA256.new
    sig = assert_send_type "(OpenSSL::Digest, String) -> String",
      pkey, :sign, digest, data

    assert_send_type "(OpenSSL::Digest, String, String) -> bool",
      pkey, :verify, digest, sig, data
  end

  def test_params
    assert_send_type "() -> Hash[String, OpenSSL::BN]",
      pkey, :params
  end

  private

  def pkey
    OpenSSL::PKey::RSA.new(2048)
  end
end

class OpenSSLRandomSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::Random)"

  def test_random_bytes
    assert_send_type "(Integer) -> String",
      OpenSSL::Random, :random_bytes, 4
    assert_send_type "(ToInt) -> String",
      OpenSSL::Random, :random_bytes, ToInt.new(4)
  end
end

class OpenSSLProviderSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::Provider)"

  def test_load
    # Use the default provider before loading another one explicitly, so that it stays loaded.
    OpenSSL::Digest.digest("SHA256", "data")

    provider = assert_send_type "(String) -> OpenSSL::Provider",
      OpenSSL::Provider, :load, "base"
    provider.unload
  end

  def test_provider_names
    assert_send_type "() -> Array[String]",
      OpenSSL::Provider, :provider_names
  end
end if defined?(OpenSSL::Provider)

class OpenSSLProviderTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Provider"

  def test_name
    with_provider do |provider|
      assert_send_type "() -> String",
        provider, :name
    end
  end

  def test_inspect
    with_provider do |provider|
      assert_send_type "() -> String",
        provider, :inspect
    end
  end

  def test_unload
    OpenSSL::Digest.digest("SHA256", "data")
    provider = OpenSSL::Provider.load("base")
    assert_send_type "() -> true",
      provider, :unload
  end

  private

  def with_provider
    OpenSSL::Digest.digest("SHA256", "data")
    provider = OpenSSL::Provider.load("base")
    yield provider
  ensure
    provider&.unload
  end
end if defined?(OpenSSL::Provider)


class OpenSSLSSLSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::SSL)"

  def test_verify_hostname
    assert_send_type "(String, String) -> bool",
    OpenSSL::SSL, :verify_hostname, "www.example.com", "*.example.com"
  end

  def test_verify_wildcard
    assert_send_type "(String, String) -> bool",
    OpenSSL::SSL, :verify_wildcard, "foo", "x*"
  end
end

class OpenSSLConstantsTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"

  def test_ssl_options
    %w[
      OP_ALLOW_CLIENT_RENEGOTIATION OP_CLEANSE_PLAINTEXT OP_DISABLE_TLSEXT_CA_NAMES OP_ENABLE_KTLS
      OP_ENABLE_MIDDLEBOX_COMPAT OP_IGNORE_UNEXPECTED_EOF OP_NO_ANTI_REPLAY OP_PRIORITIZE_CHACHA
    ].each do |name|
      assert_const_type "Integer", "OpenSSL::SSL::#{name}"
    end
  end

  def test_dtls_versions
    %w[DTLS1_VERSION DTLS1_2_VERSION DTLS1_3_VERSION].each do |name|
      next unless OpenSSL::SSL.const_defined?(name)

      assert_const_type "Integer", "OpenSSL::SSL::#{name}"
    end
  end

  def test_ssl_options_depending_on_openssl_version
    %w[
      OP_ECH_GREASE OP_ECH_GREASE_RETRY_CONFIG OP_ECH_IGNORE_CID OP_ECH_TRIALDECRYPT
      OP_ENABLE_KTLS_TX_ZEROCOPY_SENDFILE OP_LEGACY_EC_POINT_FORMATS OP_NO_EXTENDED_MASTER_SECRET
      OP_NO_RX_CERTIFICATE_COMPRESSION OP_NO_TX_CERTIFICATE_COMPRESSION OP_PREFER_NO_DHE_KEX
    ].each do |name|
      next unless OpenSSL::SSL.const_defined?(name)

      assert_const_type "Integer", "OpenSSL::SSL::#{name}"
    end
  end

  def test_pkcs12_key_usage
    assert_const_type "Integer", "OpenSSL::PKCS12::KEY_EX"
    assert_const_type "Integer", "OpenSSL::PKCS12::KEY_SIG"
  end

  def test_pkcs7_signer
    assert_const_type "singleton(OpenSSL::PKCS7::SignerInfo)", "OpenSSL::PKCS7::Signer"
  end

  def test_cipher_auth_tag_error
    omit "OpenSSL::Cipher::AuthTagError is not available" unless OpenSSL::Cipher.const_defined?(:AuthTagError)

    assert_const_type "singleton(OpenSSL::Cipher::AuthTagError)", "OpenSSL::Cipher::AuthTagError"
    assert_const_type "singleton(OpenSSL::Cipher::CipherError)", "OpenSSL::Cipher::AuthTagError"
  end
end

module OpenSSLSSLFixtures
  module_function

  def key
    @key ||= OpenSSL::PKey::EC.generate("prime256v1")
  end

  def cert
    @cert ||= OpenSSL::X509::Certificate.new.tap do |cert|
      cert.version = 2
      cert.serial = 1
      cert.subject = cert.issuer = OpenSSL::X509::Name.parse("/CN=localhost")
      cert.public_key = key
      cert.not_before = Time.now - 60
      cert.not_after = Time.now + 3600
      cert.sign(key, "SHA256")
    end
  end

  def server_context
    OpenSSL::SSL::SSLContext.new.tap do |ctx|
      ctx.cert = cert
      ctx.key = key
    end
  end

  # Yields a client and a server SSLSocket after a completed handshake.
  def connected(server_ctx = server_context, client_ctx = OpenSSL::SSL::SSLContext.new)
    tcp_server = TCPServer.new("127.0.0.1", 0)
    client_io = TCPSocket.new("127.0.0.1", tcp_server.addr[1])
    server_io = tcp_server.accept
    client = OpenSSL::SSL::SSLSocket.new(client_io, client_ctx)
    server = OpenSSL::SSL::SSLSocket.new(server_io, server_ctx)
    accept = Thread.new { server.accept }
    client.connect
    accept.join
    yield client, server
  ensure
    client&.close
    server&.close
    tcp_server&.close
  end
end

class OpenSSLSSLSSLServerTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::SSL::SSLServer"

  def test_listen
    with_server do |server|
      assert_send_type "() -> void",
        server, :listen
      assert_send_type "(Integer) -> void",
        server, :listen, 5
    end
  end

  def test_shutdown
    with_server do |server|
      assert_send_type "() -> void",
        server, :shutdown
    end
    with_server do |server|
      assert_send_type "(Symbol) -> void",
        server, :shutdown, :RDWR
    end
  end

  private

  def with_server
    tcp_server = TCPServer.new("127.0.0.1", 0)
    yield OpenSSL::SSL::SSLServer.new(tcp_server, OpenSSLSSLFixtures.server_context)
  ensure
    tcp_server&.close
  end
end

class OpenSSLSSLSSLContextSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::SSL::SSLContext)"

  def test_dtls
    omit "OpenSSL::SSL::SSLContext.dtls is not available" unless OpenSSL::SSL::SSLContext.respond_to?(:dtls)

    assert_send_type "() -> OpenSSL::SSL::SSLContext",
      OpenSSL::SSL::SSLContext, :dtls
  end
end

class OpenSSLSSLSSLContextTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::SSL::SSLContext"

  def test_ciphersuites=
    assert_send_type "(String) -> String",
      OpenSSL::SSL::SSLContext.new, :ciphersuites=, "TLS_AES_128_GCM_SHA256"
    assert_send_type "(Array[String]) -> Array[String]",
      OpenSSL::SSL::SSLContext.new, :ciphersuites=, ["TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384"]
  end

  def test_client_sigalgs=
    omit "OpenSSL::SSL::SSLContext#client_sigalgs= is not available" unless OpenSSL::SSL::SSLContext.method_defined?(:client_sigalgs=)

    assert_send_type "(String) -> String",
      OpenSSL::SSL::SSLContext.new, :client_sigalgs=, "ECDSA+SHA256"
  end

  def test_groups=
    omit "OpenSSL::SSL::SSLContext#groups= is not available" unless OpenSSL::SSL::SSLContext.method_defined?(:groups=)

    assert_send_type "(String) -> String",
      OpenSSL::SSL::SSLContext.new, :groups=, "P-256"
  end

  def test_keylog_cb
    ctx = OpenSSL::SSL::SSLContext.new
    assert_send_type "() -> nil",
      ctx, :keylog_cb

    callback = proc { |ssl, line| }
    assert_send_type "(^(OpenSSL::SSL::SSLSocket, String) -> void) -> ^(OpenSSL::SSL::SSLSocket, String) -> void",
      ctx, :keylog_cb=, callback
    assert_send_type "() -> ^(OpenSSL::SSL::SSLSocket, String) -> void",
      ctx, :keylog_cb

    assert_send_type "(nil) -> nil",
      OpenSSL::SSL::SSLContext.new, :keylog_cb=, nil
  end

  def test_sigalgs=
    omit "OpenSSL::SSL::SSLContext#sigalgs= is not available" unless OpenSSL::SSL::SSLContext.method_defined?(:sigalgs=)

    assert_send_type "(String) -> String",
      OpenSSL::SSL::SSLContext.new, :sigalgs=, "ECDSA+SHA256"
  end

  def test_srtp_profiles=
    omit "OpenSSL::SSL::SSLContext#srtp_profiles= is not available" unless OpenSSL::SSL::SSLContext.method_defined?(:srtp_profiles=)

    assert_send_type "(String) -> String",
      OpenSSL::SSL::SSLContext.dtls, :srtp_profiles=, "SRTP_AEAD_AES_128_GCM:SRTP_AES128_CM_SHA1_80"
    assert_send_type "(ToStr) -> String",
      OpenSSL::SSL::SSLContext.dtls, :srtp_profiles=, ToStr.new("SRTP_AEAD_AES_128_GCM:SRTP_AES128_CM_SHA1_80")
  end

  def test_tmp_dh=
    dh = OpenSSL::PKey.generate_parameters("DH", "group" => "ffdhe2048")
    assert_send_type "(OpenSSL::PKey::DH) -> OpenSSL::PKey::DH",
      OpenSSL::SSL::SSLContext.new, :tmp_dh=, dh
  end
end

class OpenSSLSSLSSLSocketTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::SSL::SSLSocket"

  def test_accept
    tcp_server = TCPServer.new("127.0.0.1", 0)
    client = OpenSSL::SSL::SSLSocket.new(TCPSocket.new("127.0.0.1", tcp_server.addr[1]))
    server = OpenSSL::SSL::SSLSocket.new(tcp_server.accept, OpenSSLSSLFixtures.server_context)
    connect = Thread.new { client.connect }

    assert_send_type "(timeout: Integer) -> OpenSSL::SSL::SSLSocket",
      server, :accept, timeout: 10
  ensure
    connect&.join
    client&.close
    server&.close
    tcp_server&.close
  end

  def test_accept_nonblock
    OpenSSLSSLFixtures.connected do |_client, server|
      assert_send_type "() -> OpenSSL::SSL::SSLSocket",
        server, :accept_nonblock
      assert_send_type "(exception: false) -> OpenSSL::SSL::SSLSocket",
        server, :accept_nonblock, exception: false
      assert_send_type "(exception: nil) -> OpenSSL::SSL::SSLSocket",
        server, :accept_nonblock, exception: nil
    end
  end

  def test_add_certificate
    omit "OpenSSL::SSL::SSLSocket#add_certificate is not available" unless OpenSSL::SSL::SSLSocket.method_defined?(:add_certificate)

    unix_pair do |ssl|
      assert_send_type "(OpenSSL::X509::Certificate, OpenSSL::PKey::PKey) -> OpenSSL::SSL::SSLSocket",
        ssl, :add_certificate, OpenSSLSSLFixtures.cert, OpenSSLSSLFixtures.key
      assert_send_type "(OpenSSL::X509::Certificate, OpenSSL::PKey::PKey, Array[OpenSSL::X509::Certificate]) -> OpenSSL::SSL::SSLSocket",
        ssl, :add_certificate, OpenSSLSSLFixtures.cert, OpenSSLSSLFixtures.key, [OpenSSLSSLFixtures.cert]
    end
  end

  def test_close_read
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> nil",
        client, :close_read
    end
  end

  def test_close_write
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> nil",
        client, :close_write
    end
  end

  def test_connect
    tcp_server = TCPServer.new("127.0.0.1", 0)
    client = OpenSSL::SSL::SSLSocket.new(TCPSocket.new("127.0.0.1", tcp_server.addr[1]))
    server = OpenSSL::SSL::SSLSocket.new(tcp_server.accept, OpenSSLSSLFixtures.server_context)
    accept = Thread.new { server.accept }

    assert_send_type "(timeout: Integer) -> OpenSSL::SSL::SSLSocket",
      client, :connect, timeout: 10
  ensure
    accept&.join
    client&.close
    server&.close
    tcp_server&.close
  end

  def test_connect_nonblock
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> OpenSSL::SSL::SSLSocket",
        client, :connect_nonblock
      assert_send_type "(exception: false) -> OpenSSL::SSL::SSLSocket",
        client, :connect_nonblock, exception: false
      assert_send_type "(exception: nil) -> OpenSSL::SSL::SSLSocket",
        client, :connect_nonblock, exception: nil
    end
  end

  def test_export_keying_material
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "(String, Integer) -> String",
        client, :export_keying_material, "EXPERIMENTAL", 16
      assert_send_type "(String, ToInt, String) -> String",
        client, :export_keying_material, "EXPERIMENTAL", ToInt.new(16), "context"
      assert_send_type "(String, Integer, nil) -> String",
        client, :export_keying_material, "EXPERIMENTAL", 16, nil
    end
  end

  def test_group
    omit "OpenSSL::SSL::SSLSocket#group is not available" unless OpenSSL::SSL::SSLSocket.method_defined?(:group)

    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> String",
        client, :group
    end
  end

  def test_max_version=
    omit "OpenSSL::SSL::SSLSocket#max_version= is not available" unless OpenSSL::SSL::SSLSocket.method_defined?(:max_version=)

    unix_pair do |ssl|
      assert_send_type "(Integer) -> Integer",
        ssl, :max_version=, OpenSSL::SSL::TLS1_3_VERSION
      assert_send_type "(Symbol) -> Symbol",
        ssl, :max_version=, :TLS1_2
      assert_send_type "(nil) -> nil",
        ssl, :max_version=, nil
    end
  end

  def test_min_version=
    omit "OpenSSL::SSL::SSLSocket#min_version= is not available" unless OpenSSL::SSL::SSLSocket.method_defined?(:min_version=)

    unix_pair do |ssl|
      assert_send_type "(Integer) -> Integer",
        ssl, :min_version=, OpenSSL::SSL::TLS1_2_VERSION
      assert_send_type "(Symbol) -> Symbol",
        ssl, :min_version=, :TLS1_2
      assert_send_type "(nil) -> nil",
        ssl, :min_version=, nil
    end
  end

  def test_peer_sigalg
    omit "OpenSSL::SSL::SSLSocket#peer_sigalg is not available" unless OpenSSL::SSL::SSLSocket.method_defined?(:peer_sigalg)

    OpenSSLSSLFixtures.connected do |client, server|
      assert_send_type "() -> String",
        client, :peer_sigalg
      assert_send_type "() -> nil",
        server, :peer_sigalg
    end
  end

  def test_sigalg
    omit "OpenSSL::SSL::SSLSocket#sigalg is not available" unless OpenSSL::SSL::SSLSocket.method_defined?(:sigalg)

    OpenSSLSSLFixtures.connected do |client, server|
      assert_send_type "() -> String",
        server, :sigalg
      assert_send_type "() -> nil",
        client, :sigalg
    end
  end

  def test_ssl_shutdown
    omit "OpenSSL::SSL::SSLSocket#ssl_shutdown is not available" unless OpenSSL::SSL::SSLSocket.method_defined?(:ssl_shutdown)

    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> (0 | 1)",
        client, :ssl_shutdown
    end
  end

  def test_addr
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> [String, Integer, String, String]",
        client, :addr
    end

    unix_pair do |ssl|
      assert_send_type "() -> [String, String]",
        ssl, :addr
    end
  end

  def test_peeraddr
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> [String, Integer, String, String]",
        client, :peeraddr
    end

    unix_pair do |ssl|
      assert_send_type "() -> [String, String]",
        ssl, :peeraddr
    end
  end

  def test_close_on_exec
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "(bool) -> bool",
        client, :close_on_exec=, false
      assert_send_type "(bool) -> bool",
        client, :close_on_exec=, true
      assert_send_type "() -> bool",
        client, :close_on_exec?
    end
  end

  def test_local_address
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> Addrinfo",
        client, :local_address
    end
  end

  def test_remote_address
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> Addrinfo",
        client, :remote_address
    end
  end

  def test_sysread_nonblock
    OpenSSLSSLFixtures.connected do |client, server|
      assert_send_type "(Integer, exception: false) -> :wait_readable",
        server, :sysread_nonblock, 1, exception: false

      client.syswrite("abcdef")
      server.to_io.wait_readable(10)
      assert_send_type "(Integer) -> String",
        server, :sysread_nonblock, 1
      assert_send_type "(Integer, String) -> String",
        server, :sysread_nonblock, 1, +""
      assert_send_type "(Integer, nil, exception: true) -> String",
        server, :sysread_nonblock, 1, nil, exception: true
      assert_send_type "(Integer, exception: false) -> String",
        server, :sysread_nonblock, 1, exception: false
      assert_send_type "(Integer, exception: nil) -> String",
        server, :sysread_nonblock, 1, exception: nil

      client.close
      server.sysread(1)
      server.to_io.wait_readable(10)
      assert_send_type "(Integer, exception: false) -> nil",
        server, :sysread_nonblock, 1, exception: false
    end
  end

  def test_syswrite_nonblock
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "(String) -> Integer",
        client, :syswrite_nonblock, "a"
      assert_send_type "(String, exception: true) -> Integer",
        client, :syswrite_nonblock, "a", exception: true
      assert_send_type "(String, exception: false) -> Integer",
        client, :syswrite_nonblock, "a", exception: false
      assert_send_type "(String, exception: nil) -> Integer",
        client, :syswrite_nonblock, "a", exception: nil

      chunk = "x" * 16384
      10_000.times do
        break if client.__send__(:syswrite_nonblock, chunk, exception: false) == :wait_writable
      end
      assert_send_type "(String, exception: false) -> :wait_writable",
        client, :syswrite_nonblock, chunk, exception: false
    end
  end

  def test_timeout
    omit "IO#timeout is not available" unless IO.method_defined?(:timeout)

    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "() -> nil",
        client, :timeout
      assert_send_type "(Float) -> Float",
        client, :timeout=, 1.5
      assert_send_type "() -> Float",
        client, :timeout
      assert_send_type "(Integer) -> Integer",
        client, :timeout=, 2
      assert_send_type "(nil) -> nil",
        client, :timeout=, nil
    end
  end

  def test_wait
    OpenSSLSSLFixtures.connected do |client, server|
      server.write("x")
      assert_send_type "(Integer, Integer) -> Integer",
        client, :wait, IO::READABLE, 1
      assert_send_type "(Integer) -> TCPSocket",
        client, :wait, 1
      assert_send_type "(Integer, :write) -> TCPSocket",
        client, :wait, 1, :write
    end
  end

  def test_wait_readable
    OpenSSLSSLFixtures.connected do |client, server|
      assert_send_type "(Float) -> nil",
        server, :wait_readable, 0.01
      server.write("x")
      assert_send_type "(Integer) -> TCPSocket",
        client, :wait_readable, 1
    end
  end

  def test_wait_writable
    OpenSSLSSLFixtures.connected do |client, _server|
      assert_send_type "(Integer) -> TCPSocket",
        client, :wait_writable, 1
      assert_send_type "() -> TCPSocket",
        client, :wait_writable
    end
  end

  private

  def unix_pair
    omit "UNIXSocket is not available" unless defined?(UNIXSocket)

    a, b = UNIXSocket.pair
    yield OpenSSL::SSL::SSLSocket.new(a)
  ensure
    a&.close
    b&.close
  end
end

class OpenSSLSSLDTLSSocketSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::SSL::DTLSSocket)"

  def test_new
    omit "OpenSSL::SSL::DTLSSocket is not available" unless defined?(OpenSSL::SSL::DTLSSocket)

    udp = UDPSocket.new
    assert_send_type "(UDPSocket) -> OpenSSL::SSL::DTLSSocket",
      OpenSSL::SSL::DTLSSocket, :new, udp
    assert_send_type "(UDPSocket, OpenSSL::SSL::SSLContext) -> OpenSSL::SSL::DTLSSocket",
      OpenSSL::SSL::DTLSSocket, :new, udp, OpenSSL::SSL::SSLContext.dtls
    assert_send_type "(UDPSocket, OpenSSL::SSL::SSLContext, sync_close: bool) -> OpenSSL::SSL::DTLSSocket",
      OpenSSL::SSL::DTLSSocket, :new, udp, OpenSSL::SSL::SSLContext.dtls, sync_close: true
  ensure
    udp&.close
  end
end

class OpenSSLSSLDTLSSocketTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::SSL::DTLSSocket"

  def test_event_timeout
    dtls_socket do |dtls|
      assert_send_type "() -> nil",
        dtls, :event_timeout
    end
  end

  def test_handle_events
    dtls_socket do |dtls|
      assert_send_type "() -> nil",
        dtls, :handle_events
    end
  end

  def test_mtu=
    dtls_socket do |dtls|
      assert_send_type "(Integer) -> Integer",
        dtls, :mtu=, 1200
      assert_send_type "(ToInt) -> ToInt",
        dtls, :mtu=, ToInt.new(1200)
    end
  end

  def test_srtp_profile
    omit "OpenSSL::SSL::DTLSSocket#srtp_profile is not available" if defined?(OpenSSL::SSL::DTLSSocket) && !OpenSSL::SSL::DTLSSocket.method_defined?(:srtp_profile)

    dtls_socket do |dtls|
      assert_send_type "() -> nil",
        dtls, :srtp_profile
    end
  end

  private

  def dtls_socket
    omit "OpenSSL::SSL::DTLSSocket is not available" unless defined?(OpenSSL::SSL::DTLSSocket)

    udp = UDPSocket.new
    yield OpenSSL::SSL::DTLSSocket.new(udp)
  ensure
    udp&.close
  end
end

class OpenSSLTimestampFactoryTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Timestamp::Factory"

  def test_additional_certs
    fct = factory
    assert_send_type "() -> nil",
      fct, :additional_certs
    assert_send_type "(Array[OpenSSL::X509::Certificate]) -> Array[OpenSSL::X509::Certificate]",
      fct, :additional_certs=, [cert]
    assert_send_type "() -> Array[OpenSSL::X509::Certificate]",
      fct, :additional_certs
  end

  def test_allowed_digests
    fct = factory
    assert_send_type "() -> nil",
      fct, :allowed_digests
    assert_send_type "(Array[String]) -> Array[String]",
      fct, :allowed_digests=, ["sha1"]
    assert_send_type "() -> Array[String]",
      fct, :allowed_digests
  end

  private

  def factory
    OpenSSL::Timestamp::Factory.new
  end

  def cert
    OpenSSL::X509::Certificate.new
  end
end if OpenSSL.const_defined?(:Timestamp)

class OpenSSLX509AttributeTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::Attribute"

  def test_oid
    assert_send_type "() -> String",
      attribute, :oid
    assert_send_type "(String) -> String",
      attribute, :oid=, "extReq"
  end

  def test_value
    assert_send_type "() -> OpenSSL::ASN1::Set",
      attribute, :value
    assert_send_type "(OpenSSL::ASN1::Set) -> OpenSSL::ASN1::Set",
      attribute, :value=, OpenSSL::ASN1::Set.new([OpenSSL::ASN1::UTF8String("abc123")])
  end

  private

  def attribute
    test_der = "\x30\x15\x06\x09\x2a\x86\x48\x86\xf7\x0d\x01\x09\x07\x31\x08" \
      "\x0c\x06\x61\x62\x63\x31\x32\x33".b
    OpenSSL::X509::Attribute.new(test_der)
  end
end


class OpenSSLX509CertificateTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::Certificate"

  def test_issuer
    assert_send_type "() -> OpenSSL::X509::Name",
      cert, :issuer
  end

  def test_subject
    assert_send_type "() -> OpenSSL::X509::Name",
      cert, :subject
  end

  def test_public_key
    assert_send_type "() -> OpenSSL::PKey::PKey",
      cert, :public_key
  end

  def test_tbs_bytes
    assert_send_type "() -> String",
      OpenSSLMiscFixtures.cert, :tbs_bytes
  end

  def test_sign
    key = OpenSSL::PKey::EC.generate("prime256v1")

    assert_send_type "(OpenSSL::PKey::PKey, String) -> OpenSSL::X509::Certificate",
      unsigned_cert(key), :sign, key, "SHA256"
    assert_send_type "(OpenSSL::PKey::PKey, OpenSSL::Digest) -> OpenSSL::X509::Certificate",
      unsigned_cert(key), :sign, key, OpenSSL::Digest.new("SHA256")
  end

  def test_sign_without_digest
    omit "Signing without a digest requires openssl gem 3.3.0 or later" if Gem::Version.new(OpenSSL::VERSION) < Gem::Version.new("3.3.0")

    # Keys such as Ed25519 and ML-DSA require nil as the digest.
    key = OpenSSL::PKey.generate_key("ED25519")

    assert_send_type "(OpenSSL::PKey::PKey, nil) -> OpenSSL::X509::Certificate",
      unsigned_cert(key), :sign, key, nil
  end

  def test_version_assign
    assert_send_type "(ToInt) -> void",
      cert, :version=, ToInt.new(2)
  end

  private

  def unsigned_cert(key)
    OpenSSL::X509::Certificate.new.tap do |cert|
      cert.version = 2
      cert.serial = 1
      cert.subject = cert.issuer = OpenSSL::X509::Name.parse("/CN=RBS")
      cert.public_key = key
      cert.not_before = Time.now - 60
      cert.not_after = Time.now + 3600
    end
  end

  def cert
    key = OpenSSL::PKey::RSA.new 2048
    cert = OpenSSL::X509::Certificate.new
    cert.public_key = key.public_key
    cert
  end
end


class OpenSSLX509RequestTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::Request"

  def test_sign
    key = OpenSSL::PKey::EC.generate("prime256v1")

    assert_send_type "(OpenSSL::PKey::PKey, String) -> OpenSSL::X509::Request",
      unsigned_request(key), :sign, key, "SHA256"
    assert_send_type "(OpenSSL::PKey::PKey, OpenSSL::Digest) -> OpenSSL::X509::Request",
      unsigned_request(key), :sign, key, OpenSSL::Digest.new("SHA256")
  end

  def test_sign_without_digest
    omit "Signing without a digest requires openssl gem 3.3.0 or later" if Gem::Version.new(OpenSSL::VERSION) < Gem::Version.new("3.3.0")

    key = OpenSSL::PKey.generate_key("ED25519")

    assert_send_type "(OpenSSL::PKey::PKey, nil) -> OpenSSL::X509::Request",
      unsigned_request(key), :sign, key, nil
  end

  private

  def unsigned_request(key)
    OpenSSL::X509::Request.new.tap do |req|
      req.subject = OpenSSL::X509::Name.parse("/CN=RBS")
      req.public_key = key
    end
  end
end


class OpenSSLX509CRLTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::CRL"

  def test_sign
    key = OpenSSL::PKey::EC.generate("prime256v1")

    assert_send_type "(OpenSSL::PKey::PKey, String) -> OpenSSL::X509::CRL",
      unsigned_crl, :sign, key, "SHA256"
    assert_send_type "(OpenSSL::PKey::PKey, OpenSSL::Digest) -> OpenSSL::X509::CRL",
      unsigned_crl, :sign, key, OpenSSL::Digest.new("SHA256")
  end

  def test_sign_without_digest
    omit "Signing without a digest requires openssl gem 3.3.0 or later" if Gem::Version.new(OpenSSL::VERSION) < Gem::Version.new("3.3.0")

    key = OpenSSL::PKey.generate_key("ED25519")

    assert_send_type "(OpenSSL::PKey::PKey, nil) -> OpenSSL::X509::CRL",
      unsigned_crl, :sign, key, nil
  end

  def test_by_serial
    omit "OpenSSL::X509::CRL#by_serial is not available" unless OpenSSL::X509::CRL.method_defined?(:by_serial)

    assert_send_type "(Integer) -> OpenSSL::X509::Revoked",
      crl, :by_serial, 1
    assert_send_type "(OpenSSL::BN) -> OpenSSL::X509::Revoked",
      crl, :by_serial, OpenSSL::BN.new(1)
    assert_send_type "(Integer) -> nil",
      crl, :by_serial, 2
  end

  private

  def unsigned_crl
    OpenSSL::X509::CRL.new.tap do |crl|
      crl.issuer = OpenSSL::X509::Name.parse("/CN=RBS")
      crl.last_update = Time.now - 60
      crl.next_update = Time.now + 3600
    end
  end

  def crl
    revoked = OpenSSL::X509::Revoked.new
    revoked.serial = 1
    revoked.time = Time.now

    crl = OpenSSL::X509::CRL.new
    crl.version = 1
    crl.issuer = OpenSSL::X509::Name.parse("/CN=CA")
    crl.last_update = Time.now
    crl.next_update = Time.now + 3600
    crl.add_revoked(revoked)
    crl.sign(OpenSSL::PKey::RSA.new(2048), OpenSSL::Digest.new("SHA256"))
    crl
  end
end


class OpenSSLX509ExtensionTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::Extension"

  def test_oid
    assert_send_type "() -> String",
      extension, :oid
    assert_send_type "(String) -> String",
     extension, :oid=, "extReq"
  end

  def test_value
    assert_send_type "() -> String",
      extension, :value
    assert_send_type "(OpenSSL::ASN1::Set) -> String",
      extension, :value=, OpenSSL::ASN1::Set.new([OpenSSL::ASN1::UTF8String("abc123")])
  end

  private

  def extension
    basic_constraints_value = OpenSSL::ASN1::Sequence([
      OpenSSL::ASN1::Boolean(true),   # CA
      OpenSSL::ASN1::Integer(2)       # pathlen
    ])
    basic_constraints = OpenSSL::ASN1::Sequence([
      OpenSSL::ASN1::ObjectId("basicConstraints"),
      OpenSSL::ASN1::Boolean(true),
      OpenSSL::ASN1::OctetString(basic_constraints_value.to_der),
    ])
    OpenSSL::X509::Extension.new(basic_constraints.to_der)
  end
end

class OpenSSLX509NameSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::X509::Name)"

  def test_parse
    assert_send_type "(String) -> OpenSSL::X509::Name",
      OpenSSL::X509::Name, :parse, "/CN=nobody/DC=example"
  end

end

class OpenSSLX509NameTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::Name"

  def test_add_entry
    assert_send_type "(String, String) -> OpenSSL::X509::Name",
      name, :add_entry, "C", "anybody"
  end

  def test_to_a
    assert_send_type "() -> Array[[String, String, Integer]]",
      name, :to_a
  end

  private

  def name
    OpenSSL::X509::Name.parse('/CN=nobody/DC=example')
  end
end

module OpenSSLMiscFixtures
  module_function

  def key
    @key ||= OpenSSL::PKey::RSA.new(2048)
  end

  # A self-signed certificate that can sign time stamps.
  def cert
    @cert ||= OpenSSL::X509::Certificate.new.tap do |cert|
      cert.version = 2
      cert.serial = 1
      cert.subject = cert.issuer = OpenSSL::X509::Name.parse("/CN=RBS TSA")
      cert.public_key = key
      cert.not_before = Time.now - 60
      cert.not_after = Time.now + 3600
      ef = OpenSSL::X509::ExtensionFactory.new(cert, cert)
      cert.add_extension(ef.create_extension("extendedKeyUsage", "timeStamping", true))
      cert.sign(key, "SHA256")
    end
  end

  def ts_request
    OpenSSL::Timestamp::Request.new.tap do |req|
      req.algorithm = "SHA256"
      req.message_imprint = OpenSSL::Digest.digest("SHA256", "data")
      req.cert_requested = true
    end
  end

  def ts_response
    factory = OpenSSL::Timestamp::Factory.new
    factory.gen_time = Time.now
    factory.serial_number = 1
    factory.default_policy_id = "1.2.3.4.5"
    factory.allowed_digests = ["sha256"]
    factory.create_timestamp(key, cert, ts_request)
  end
end

class OpenSSLX509StoreTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::Store"

  def test_clear_flags
    omit "OpenSSL::X509::Store#clear_flags is not available" unless OpenSSL::X509::Store.method_defined?(:clear_flags)

    assert_send_type "() -> nil",
      OpenSSL::X509::Store.new, :clear_flags
    assert_send_type "(nil) -> nil",
      OpenSSL::X509::Store.new, :clear_flags, nil
    assert_send_type "(Integer) -> nil",
      OpenSSL::X509::Store.new, :clear_flags, OpenSSL::X509::V_FLAG_CRL_CHECK
    assert_send_type "(ToInt) -> nil",
      OpenSSL::X509::Store.new, :clear_flags, ToInt.new(OpenSSL::X509::V_FLAG_CRL_CHECK)
  end

  def test_flags
    omit "OpenSSL::X509::Store#flags is not available" unless OpenSSL::X509::Store.method_defined?(:flags)

    assert_send_type "() -> Integer",
      OpenSSL::X509::Store.new, :flags
  end
end

class OpenSSLX509StoreContextTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::X509::StoreContext"

  def test_clear_flags
    omit "OpenSSL::X509::StoreContext#clear_flags is not available" unless OpenSSL::X509::StoreContext.method_defined?(:clear_flags)

    assert_send_type "() -> nil",
      store_context, :clear_flags
    assert_send_type "(nil) -> nil",
      store_context, :clear_flags, nil
    assert_send_type "(Integer) -> nil",
      store_context, :clear_flags, OpenSSL::X509::V_FLAG_CRL_CHECK
    assert_send_type "(ToInt) -> nil",
      store_context, :clear_flags, ToInt.new(OpenSSL::X509::V_FLAG_CRL_CHECK)
  end

  def test_flags
    omit "OpenSSL::X509::StoreContext#flags is not available" unless OpenSSL::X509::StoreContext.method_defined?(:flags)

    assert_send_type "() -> Integer",
      store_context, :flags
  end

  private

  def store_context
    OpenSSL::X509::StoreContext.new(OpenSSL::X509::Store.new)
  end
end

class OpenSSLX509CertificateSingletonTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "singleton(::OpenSSL::X509::Certificate)"

  def test_load_file
    Tempfile.create(["cert", ".pem"]) do |file|
      file.write(OpenSSLMiscFixtures.cert.to_pem * 2)
      file.flush

      assert_send_type "(String) -> Array[OpenSSL::X509::Certificate]",
        OpenSSL::X509::Certificate, :load_file, file.path
      assert_send_type "(Pathname) -> Array[OpenSSL::X509::Certificate]",
        OpenSSL::X509::Certificate, :load_file, Pathname(file.path)
    end
  end
end

class OpenSSLOpenSSLErrorTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::OpenSSLError"

  def test_errors
    omit "OpenSSL::OpenSSLError#errors is not available" unless OpenSSL::OpenSSLError.method_defined?(:errors)

    error = begin
      OpenSSL::X509::Certificate.new("not a certificate")
    rescue OpenSSL::OpenSSLError => e
      e
    end
    assert_send_type "() -> Array[String]",
      error, :errors
    assert_send_type "() -> nil",
      OpenSSL::OpenSSLError.new("message"), :errors
  end
end

class OpenSSLPKCS12Test < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::PKCS12"

  def test_set_mac
    p12 = OpenSSL::PKCS12.create("pass", "name", OpenSSLMiscFixtures.key, OpenSSLMiscFixtures.cert)
    assert_send_type "(String) -> nil",
      p12, :set_mac, "pass"
    assert_send_type "(String, String, Integer, String) -> nil",
      p12, :set_mac, "pass", "saltsalt", 2048, "SHA256"
    assert_send_type "(String, nil, nil, OpenSSL::Digest) -> nil",
      p12, :set_mac, "pass", nil, nil, OpenSSL::Digest.new("SHA256")
  end
end

class OpenSSLPKCS7Test < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::PKCS7"

  def test_to_text
    p7 = OpenSSL::PKCS7.sign(OpenSSLMiscFixtures.cert, OpenSSLMiscFixtures.key, "data")
    assert_send_type "() -> String",
      p7, :to_text
  end
end

class OpenSSLTimestampRequestTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Timestamp::Request"

  def test_to_text
    assert_send_type "() -> String",
      OpenSSLMiscFixtures.ts_request, :to_text
  end
end if OpenSSL.const_defined?(:Timestamp)

class OpenSSLTimestampResponseTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Timestamp::Response"

  def test_to_text
    assert_send_type "() -> String",
      OpenSSLMiscFixtures.ts_response, :to_text
  end
end if OpenSSL.const_defined?(:Timestamp)

class OpenSSLTimestampTokenInfoTest < Test::Unit::TestCase
  include TestHelper
  library "openssl"
  testing "::OpenSSL::Timestamp::TokenInfo"

  def test_to_text
    assert_send_type "() -> String",
      OpenSSLMiscFixtures.ts_response.token_info, :to_text
  end
end if OpenSSL.const_defined?(:Timestamp)
