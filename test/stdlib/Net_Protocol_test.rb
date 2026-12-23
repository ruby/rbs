require_relative "test_helper"
require "net/protocol"

class NetProtocolConstantsTest < Test::Unit::TestCase
  include TestHelper

  library "net-protocol"
  testing "singleton(::Net::Protocol)"

  def test_VERSION
    assert_const_type "String", "Net::Protocol::VERSION"
  end

  def test_ProtocRetryError
    assert_const_type "singleton(::Net::ProtoRetriableError)", "Net::ProtocRetryError"
  end
end

class NetReadTimeoutSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "net-protocol"
  testing "singleton(::Net::ReadTimeout)"

  def test_new
    assert_send_type "() -> Net::ReadTimeout", Net::ReadTimeout, :new
    assert_send_type "(nil) -> Net::ReadTimeout", Net::ReadTimeout, :new, nil
    assert_send_type "(IO) -> Net::ReadTimeout", Net::ReadTimeout, :new, $stdin
  end
end

class NetReadTimeoutTest < Test::Unit::TestCase
  include TestHelper

  library "net-protocol"
  testing "::Net::ReadTimeout"

  def test_io
    assert_send_type "() -> nil", Net::ReadTimeout.new, :io
    assert_send_type "() -> IO", Net::ReadTimeout.new($stdin), :io
  end

  def test_message
    assert_send_type "() -> String", Net::ReadTimeout.new, :message
    assert_send_type "() -> String", Net::ReadTimeout.new($stdin), :message
  end
end

class NetWriteTimeoutSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "net-protocol"
  testing "singleton(::Net::WriteTimeout)"

  def test_new
    assert_send_type "() -> Net::WriteTimeout", Net::WriteTimeout, :new
    assert_send_type "(nil) -> Net::WriteTimeout", Net::WriteTimeout, :new, nil
    assert_send_type "(IO) -> Net::WriteTimeout", Net::WriteTimeout, :new, $stdout
  end
end

class NetWriteTimeoutTest < Test::Unit::TestCase
  include TestHelper

  library "net-protocol"
  testing "::Net::WriteTimeout"

  def test_io
    assert_send_type "() -> nil", Net::WriteTimeout.new, :io
    assert_send_type "() -> IO", Net::WriteTimeout.new($stdout), :io
  end

  def test_message
    assert_send_type "() -> String", Net::WriteTimeout.new, :message
    assert_send_type "() -> String", Net::WriteTimeout.new($stdout), :message
  end
end
