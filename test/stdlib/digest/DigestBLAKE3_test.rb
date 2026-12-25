require_relative '../test_helper'
require 'digest'

class DigestBLAKE3SingletonTest < Test::Unit::TestCase
  include TestHelper

  library 'digest'
  testing 'singleton(::Digest::BLAKE3)'

  def test_constants
    if_ruby("4.1"..) do
      assert_const_type 'String', 'Digest::BLAKE3::VERSION'
      assert_const_type 'String', 'Digest::BLAKE3::LIBRARY_VERSION'
    end
  end

  def test_hexdigest
    if_ruby("4.1"..) do
      assert_send_type '(::String) -> ::String',
                       ::Digest::BLAKE3, :hexdigest, 'abc'
    end
  end

  def test_file
    if_ruby("4.1"..) do
      with_string('README.md') do |name|
        assert_send_type '(string) -> ::Digest::BLAKE3',
                         ::Digest::BLAKE3, :file, name
      end
    end
  end
end

class DigestBLAKE3InstanceTest < Test::Unit::TestCase
  include TestHelper

  library 'digest'
  testing '::Digest::BLAKE3'

  def test_update
    if_ruby("4.1"..) do
      assert_send_type '(::String) -> ::Digest::BLAKE3',
                       ::Digest::BLAKE3.new, :update, 'abc'
      assert_send_type '() -> ::String',
                       ::Digest::BLAKE3.new, :hexdigest
      assert_send_type '() -> ::Integer',
                       ::Digest::BLAKE3.new, :digest_length
    end
  end
end
