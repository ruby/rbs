require_relative '../test_helper'
require 'digest'

class DigestCRC32SingletonTest < Test::Unit::TestCase
  include TestHelper

  library 'digest'
  testing 'singleton(::Digest::CRC32)'

  def test_hexdigest
    if_ruby("4.1"..) do
      assert_send_type '(::String) -> ::String',
                       ::Digest::CRC32, :hexdigest, 'abc'
    end
  end

  def test_file
    if_ruby("4.1"..) do
      with_string('README.md') do |name|
        assert_send_type '(string) -> ::Digest::CRC32',
                         ::Digest::CRC32, :file, name
      end
    end
  end
end

class DigestCRC32InstanceTest < Test::Unit::TestCase
  include TestHelper

  library 'digest'
  testing '::Digest::CRC32'

  def test_update
    if_ruby("4.1"..) do
      assert_send_type '(::String) -> ::Digest::CRC32',
                       ::Digest::CRC32.new, :update, 'abc'
      assert_send_type '() -> ::String',
                       ::Digest::CRC32.new, :hexdigest
      assert_send_type '() -> ::Integer',
                       ::Digest::CRC32.new, :digest_length
    end
  end
end
