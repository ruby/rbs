require_relative "test_helper"
require "open-uri"

class OpenURISingletonTest < Test::Unit::TestCase
  include TestHelper

  library "open-uri"
  testing "singleton(::URI)"

  def test_VERSION
    assert_const_type "String", "OpenURI::VERSION"
  end

  def test_URI_open
    assert_send_type "(String) -> StringIO",
                     URI, :open, "https://www.ruby-lang.org"
    assert_send_type "(String) { (StringIO) -> String } -> String",
                     URI, :open, "https://www.ruby-lang.org" do |io| io.read end
  end
end

class OpenURIMetaTest < Test::Unit::TestCase
  include TestHelper

  library "open-uri"
  testing "::OpenURI::Meta"

  def meta(content_type)
    io = StringIO.new
    OpenURI::Meta.init(io)
    io.meta_add_field("content-type", content_type)
    io
  end

  def test_charset
    assert_send_type "() -> String",
                     meta("text/html; charset=EUC-JP"), :charset
    assert_send_type "() -> String",
                     meta("text/html"), :charset
    assert_send_type "() -> nil",
                     meta("application/octet-stream"), :charset

    assert_send_type "() { () -> Integer } -> String",
                     meta("text/html; charset=EUC-JP"), :charset do 1 end
    assert_send_type "() { () -> Integer } -> Integer",
                     meta("text/html"), :charset do 1 end
  end
end
