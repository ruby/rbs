require_relative "test_helper"

class UncaughtThrowErrorTest < StdlibTest
  target UncaughtThrowError

  def test_new
    UncaughtThrowError.new(1, 2)
  end

  def test_tag
    begin
      throw :a
    rescue UncaughtThrowError => error
      error.tag
    end
  end

  def test_value
    begin
      throw :a
    rescue UncaughtThrowError => error
      error.value
    end
  end
end

class UncaughtThrowErrorSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::UncaughtThrowError)"

  def test_new
    assert_send_type(
      "(::Symbol, ::Integer) -> ::UncaughtThrowError",
      UncaughtThrowError, :new, :a, 1
    )

    assert_send_type(
      "(::Symbol, ::Integer, ::String) -> ::UncaughtThrowError",
      UncaughtThrowError, :new, :a, 1, "uncaught %p"
    )
  end
end
