require_relative "test_helper"

class RactorSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::Ractor)"

  def test_aref
    if_ruby("3.4"...) do
      assert_send_type(
        "(Symbol) -> untyped",
        Ractor, :[], :foo
      )
    end
  end

  def test_arefeq
    if_ruby("3.4"...) do
      assert_send_type(
        "(Symbol, Integer) -> Integer",
        Ractor, :[]=, :foo, 1
      )
    end
  end

  def test_count
    assert_send_type "() -> Integer",
                     Ractor, :count
  end

  def test_current
    assert_send_type "() -> Ractor",
                     Ractor, :current
  end

  def test_main
    assert_send_type "() -> Ractor",
                     Ractor, :main
  end

  def test_main?
    if_ruby("3.4"...) do
      assert_send_type "() -> bool", Ractor, :main?
    end
  end

  def test_make_shareable
    assert_send_type "(String) -> String",
                     Ractor, :make_shareable, 'foo'
    assert_send_type "(String, copy: true) -> String",
                     Ractor, :make_shareable, 'foo', copy: true
    assert_send_type "(String, copy: false) -> String",
                     Ractor, :make_shareable, 'foo', copy: false
    assert_send_type "(String, copy: nil) -> String",
                     Ractor, :make_shareable, 'foo', copy: nil
  end

  def test_new
    # TODO: it raises an error because the proc is not isolated
    # assert_send_type '() { () -> untyped } -> Ractor',
    #                  Ractor, :new do end
  end

  def test_receive
    Ractor.current.send 42
    assert_send_type "() -> Integer",
                     Ractor, :receive
  end

  def test_receive_with_timeout
    if_ruby("4.1"..) do
      Ractor.current.send 42
      assert_send_type "(timeout: Integer) -> Integer",
                       Ractor, :receive, timeout: 1
      assert_send_type "(timeout: Float) -> nil",
                       Ractor, :receive, timeout: 0.01
      assert_send_type "(timeout: Integer) -> nil",
                       Ractor, :receive, timeout: 0
    end
  end

  def test_recv
    Ractor.current.send 42
    assert_send_type "() -> Integer",
                     Ractor, :recv
  end

  def test_select
    rs = [
      Ractor.new { sleep 0.1 },
      Ractor.new { sleep 0.1 }
    ]

    assert_send_type(
      "(::Ractor, ::Ractor) -> ::Array[untyped]",
      Ractor, :select, *rs
    )

    if_ruby("4.1"..) do
      port = Ractor::Port.new
      port << 1
      assert_send_type(
        "(::Ractor::Port[untyped]) -> [::Ractor::Port[untyped], ::Integer]",
        Ractor, :select, port
      )
      assert_send_type(
        "(::Ractor::Port[untyped], timeout: ::Integer) -> nil",
        Ractor, :select, port, timeout: 0
      )
    end
  end

  def test_shareable?
    assert_send_type "(untyped) -> true",
                     Ractor, :shareable?, 42
    assert_send_type "(untyped) -> false",
                     Ractor, :shareable?, []
  end

  def test_store_if_absent
    assert_send_type(
      "(Symbol) { (nil) -> true } -> true",
      Ractor, :store_if_absent, :test_store_if_absent, &->(_x) { true }
    )
  end
end

class RactorInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::Ractor"

  def test_alive?
    if_ruby("4.1"..) do
      assert_send_type "() -> bool",
                       Ractor.current, :alive?
    end
  end

  def test_default_port
    assert_send_type(
      "() -> ::Ractor::Port[untyped]",
      Ractor.current, :default_port
    )
  end

  def test_inspect
    assert_send_type "() -> String",
                     Ractor.current, :inspect
  end

  def test_join
    ractor = Ractor.new { }

    assert_send_type(
      "() -> ::Ractor",
      ractor, :join
    )
  end

  def test_name
    unnamed = Ractor.new {}
    named = Ractor.new(name: 'foo') {}
    assert_send_type "() -> nil",
                     unnamed, :name
    assert_send_type "() -> String",
                     named, :name
  end

  def test_monitor
    ractor = Ractor.new { sleep(0.1) }

    assert_send_type(
      "(::Ractor::Port[untyped]) -> untyped",
      ractor, :monitor, Ractor::Port.new
    )
  end

  def test_send
    r = Ractor.new { sleep }

    assert_send_type "(Integer) -> Ractor",
                     r, :send, 42
    assert_send_type "(Integer, move: true) -> Ractor",
                     r, :send, 42, move: true
    assert_send_type "(Integer, move: nil) -> Ractor",
                     r, :send, 42, move: nil
  end

  def test_to_s
    assert_send_type "() -> String",
                     Ractor.current, :to_s
  end

  def test_unmonitor
    ractor = Ractor.new { sleep(0.1) }

    port = Ractor::Port.new

    ractor.monitor(port)

    assert_send_type(
      "(::Ractor::Port[untyped]) -> ::Ractor",
      ractor, :unmonitor, port
    )
  end

  def test_value
    ractor = Ractor.new { 123 }

    assert_send_type(
      "() -> ::Integer",
      ractor, :value
    )
  end
end

class RactorPortInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::Ractor::Port[untyped]"

  def test_receive
    port = Ractor::Port.new
    port << 1
    assert_send_type "() -> Integer",
                     port, :receive

    if_ruby("4.1"..) do
      port << 1
      assert_send_type "(timeout: Integer) -> Integer",
                       port, :receive, timeout: 1
      assert_send_type "(timeout: Integer) -> nil",
                       port, :receive, timeout: 0
      assert_send_type "(timeout: nil) -> Integer",
                       port.tap { _1 << 2 }, :receive, timeout: nil
    end
  end
end
