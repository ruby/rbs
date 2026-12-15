require_relative "../test_helper"

require "socket"

class AncillaryDataSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "socket"
  testing "singleton(::Socket::AncillaryData)"

  def test_new
    assert_send_type(
      "(::Symbol, ::Symbol, ::Symbol, ToStr) -> ::Socket::AncillaryData",
      Socket::AncillaryData, :new, :INET, :TCP, :NODELAY, ToStr.new("")
    )
  end

  def test_ip_pktinfo
    assert_send_type(
      "(::Addrinfo, ToInt) -> ::Socket::AncillaryData",
      Socket::AncillaryData, :ip_pktinfo, Addrinfo.ip("127.0.0.1"), ToInt.new(0)
    )
  end

  def test_ipv6_pktinfo
    assert_send_type(
      "(::Addrinfo, ToInt) -> ::Socket::AncillaryData",
      Socket::AncillaryData, :ipv6_pktinfo, Addrinfo.ip("::1"), ToInt.new(0)
    )
  end
end
