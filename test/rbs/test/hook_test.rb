require "test_helper"

require "rbs/test"
require "logger"

class RBS::Test::HookTest < Test::Unit::TestCase
  class Example
    def hello(x, y)
      raise "Aborting" if y == 0
      x + y
    end

    def world(x, y = 1)
      y.times do
        yield x
      end

      :world
    end

    def self.foo(x:, **y)
      x
    end

    def +(other)
      :plus
    end

    def **(other)
      :pow
    end

    def !~(other)
      :nmatch
    end

    def `(other)
      :backquote
    end
  end

  def setup
    super

    RBS::Test.reset_suffix()
  end

  def test_hook_operator
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |name, trace|
      traces << trace
    end

    RBS::Test::Hook.hook_instance_method(
      Example,
      :+,
      key: key
    )

    _ = Example.new + 30

    traces[0].tap do |t|
      assert_instance_of RBS::Test::CallTrace, t
      assert_equal :+, t.method_name
      assert_predicate t.method_call, :return?
      assert_equal [30], t.method_call.arguments
      assert_equal :plus, t.method_call.return_value
    end
  end

  def test_hook_operator_with_non_identifier_alias
    [
      [:**, :pow],
      [:!~, :nmatch],
      [:`, :backquote]
    ].each do |operator, return_value|
      key = SecureRandom.hex(10)

      traces = []
      RBS::Test::Observer.register(key) do |name, trace|
        traces << trace
      end

      RBS::Test::Hook.hook_instance_method(
        Example,
        operator,
        key: key
      )

      _ = Example.new.__send__(operator, 30)

      traces[0].tap do |t|
        assert_instance_of RBS::Test::CallTrace, t
        assert_equal operator, t.method_name
        assert_predicate t.method_call, :return?
        assert_equal [30], t.method_call.arguments
        assert_equal return_value, t.method_call.return_value
      end
    end
  end

  def test_hook_no_block_no_exn
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |name, trace|
      traces << trace
    end

    RBS::Test::Hook.hook_instance_method(
      Example,
      :hello,
      key: key
    )

    Example.new.hello(1, 2)

    traces[0].tap do |t|
      assert_instance_of RBS::Test::CallTrace, t
      assert_equal :hello, t.method_name
      assert_predicate t.method_call, :return?
      assert_equal [1,2], t.method_call.arguments
      assert_equal 3, t.method_call.return_value
    end
  end

  def test_hook_no_block_exn
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |name, trace|
      traces << trace
    end

    RBS::Test::Hook.hook_instance_method(
      Example,
      :hello,
      key: key
    )

    assert_raises RuntimeError do
      Example.new.hello(1, 0)
    end

    traces[0].tap do |t|
      assert_instance_of RBS::Test::CallTrace, t
      assert_equal :hello, t.method_name
      assert_equal [1, 0], t.method_call.arguments
      assert_predicate t.method_call, :exception?
      assert_instance_of RuntimeError, t.method_call.exception
      assert_equal "Aborting", t.method_call.exception.message
    end
  end

  def test_hook_with_block
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |name, trace|
      traces << trace
    end

    RBS::Test::Hook.hook_instance_method(
      Example,
      :world,
      key: key
    )

    Example.new.world(1, 2) do |x|
      :world
    end

    traces[0].tap do |t|
      assert_instance_of RBS::Test::CallTrace, t

      assert_equal :world, t.method_name

      assert_predicate t.method_call, :return?
      assert_equal [1,2], t.method_call.arguments
      assert_equal :world, t.method_call.return_value

      assert_equal 2, t.block_calls.size

      assert_equal [1], t.block_calls[0].arguments
      assert_equal :world, t.block_calls[1].return_value
    end
  end

  def test_hook_with_block_raise
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |name, trace|
      traces << trace
    end

    RBS::Test::Hook.hook_instance_method(
      Example,
      :world,
      key: key
    )

    assert_raises RuntimeError do
      Example.new.world(1, 2) do |x|
        raise "from block"
      end
    end

    traces[0].tap do |t|
      assert_instance_of RBS::Test::CallTrace, t

      assert_equal :world, t.method_name

      assert_equal [1,2], t.method_call.arguments
      assert_instance_of RuntimeError, t.method_call.exception

      assert_equal 1, t.block_calls.size

      assert_equal [1], t.block_calls[0].arguments
      assert_instance_of RuntimeError, t.block_calls[0].exception
    end
  end

  def test_hook_singleton_method
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |object, trace|
      traces << trace
    end

    RBS::Test::Hook.hook_singleton_method(
      Example,
      :foo,
      key: key
    )

    Example.foo(x: "x", hello: :world) do
      :bar
    end

    traces[0].tap do |t|
      assert_instance_of RBS::Test::CallTrace, t

      assert_equal :foo, t.method_name

      assert_predicate t.method_call, :return?
      assert_equal [{ x: "x", hello: :world }], t.method_call.arguments
      assert_equal "x", t.method_call.return_value
      assert_predicate t, :block_given
      assert_empty t.block_calls
    end
  end

  module MethodCache
    def set_integer(i)
      i
    end
  end

  class MethodCacheUser
  end

  def test_hook_instance_method_moved_to_another_class
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |object, trace|
      traces << trace
    end

    RBS::Test::Hook.hook_instance_method(MethodCache, :set_integer, key: key)

    # The UnboundMethod is the hooked wrapper, and MethodCacheUser doesn't include MethodCache
    MethodCacheUser.define_method(:set_integer, MethodCache.instance_method(:set_integer))

    assert_equal 1, MethodCacheUser.new.set_integer(1)

    traces[0].tap do |t|
      assert_equal :set_integer, t.method_name
      assert_predicate t.method_call, :return?
      assert_equal [1], t.method_call.arguments
      assert_equal 1, t.method_call.return_value
    end
  end

  def test_hook_singleton_method_of_copied_class
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |object, trace|
      traces << trace
    end

    klass = Class.new do
      def self.hello = "hello"
    end
    RBS::Test::Hook.hook_singleton_method(klass, :hello, key: key)

    # `dup` and `clone` copy the singleton class, which has the hooked method and the alias of the original method
    assert_equal "hello", klass.dup.hello
    assert_equal "hello", klass.clone.hello
    assert_equal "hello", Class.new(klass).hello

    assert_equal 3, traces.size
    traces.each do |t|
      assert_equal :hello, t.method_name
      assert_predicate t.method_call, :return?
      assert_equal "hello", t.method_call.return_value
    end
  end

  def test_hook_instance_method_of_copied_class
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |object, trace|
      traces << trace
    end

    klass = Class.new do
      def bye = "bye"
    end
    RBS::Test::Hook.hook_instance_method(klass, :bye, key: key)

    assert_equal "bye", klass.dup.new.bye
    assert_equal "bye", klass.clone.new.bye
    assert_equal "bye", klass.new.dup.bye

    assert_equal 3, traces.size
    traces.each do |t|
      assert_equal :bye, t.method_name
      assert_predicate t.method_call, :return?
      assert_equal "bye", t.method_call.return_value
    end
  end

  def test_hook_instance_method_of_copied_module
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |object, trace|
      traces << trace
    end

    mod = Module.new do
      def set_integer(i) = i
    end
    RBS::Test::Hook.hook_instance_method(mod, :set_integer, key: key)

    assert_equal 1, Class.new { include mod.dup }.new.set_integer(1)
    assert_equal 1, traces.size
  end
  def test_hook_instance_method_of_basic_object_subclass
    key = SecureRandom.hex(10)

    traces = []
    RBS::Test::Observer.register(key) do |object, trace|
      traces << trace
    end

    klass = Class.new(BasicObject) do
      def size = 1

      def each(x)
        yield x
        :each
      end
    end
    RBS::Test::Hook.hook_instance_method(klass, :size, key: key)
    RBS::Test::Hook.hook_instance_method(klass, :each, key: key)

    assert_equal 1, klass.new.size
    assert_equal :each, klass.new.each(2) {|x| x + 1 }

    assert_equal 2, traces.size
    traces[0].tap do |t|
      assert_equal :size, t.method_name
      assert_equal 1, t.method_call.return_value
      refute_predicate t, :block_given
    end
    traces[1].tap do |t|
      assert_equal :each, t.method_name
      assert_equal :each, t.method_call.return_value
      assert_predicate t, :block_given
      assert_equal 1, t.block_calls.size
      assert_equal [2], t.block_calls[0].arguments
      assert_equal 3, t.block_calls[0].return_value
    end
  end
end
