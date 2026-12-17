require_relative "test_helper"

class ThreadSingletonTest < Test::Unit::TestCase
  include TestHelper

  class Sub < Thread
  end

  testing "singleton(::Thread)"

  def test_ignore_deadlock
    assert_send_type "() -> bool", Thread, :ignore_deadlock
  end

  def test_abort_on_exception
    assert_send_type "() -> bool", Thread, :abort_on_exception
  end

  def test_report_on_exception
    assert_send_type "() -> bool", Thread, :report_on_exception
  end

  def test_handle_interrupt
    assert_send_type  "(Hash[Class, :never]) { (nil) -> Integer } -> Integer",
                      Thread, :handle_interrupt, { RuntimeError => :never } do 1 end
    assert_send_type  "(Hash[Class, :immediate | :on_blocking]) { (nil) -> String } -> String",
                      Thread, :handle_interrupt, { Object => :immediate, RuntimeError => :on_blocking } do "x" end
  end

  def test_new
    assert_send_type  "() { () -> untyped } -> Thread",
                      Thread, :new do 1 end
    assert_send_type  "(Integer, nil) { (Integer, nil) -> untyped } -> Thread",
                      Thread, :new, 1, nil do |a, b| [a, b] end

    a_proc = proc { "do something..." }
    assert_send_type  "() { () -> untyped } -> Thread",
                      Thread, :new, &a_proc
  end

  def test_start
    assert_send_type  "() { () -> Integer } -> Thread",
                      Thread, :start do 1 end

    assert_send_type "() { () -> Integer } -> ThreadSingletonTest::Sub",
                     Sub, :start do 1 end
  end

  def test_fork
    assert_send_type  "() { () -> Integer } -> Thread",
                      Thread, :fork do 1 end

    assert_send_type "() { () -> Integer } -> ThreadSingletonTest::Sub",
                     Sub, :fork do 1 end
  end

  def test_kill
    sub = Sub.new {}
    assert_send_type "(ThreadSingletonTest::Sub) -> ThreadSingletonTest::Sub", Sub, :kill, sub
  end

  def test_each_caller_location
    assert_send_type(
      "() { (Thread::Backtrace::Location) -> Integer } -> nil",
      Thread, :each_caller_location, &-> (loc) { 3 }
    )

    omit_if(RUBY_VERSION < "3.4")

    assert_send_type(
      "(Integer) { (Thread::Backtrace::Location) -> Integer } -> nil",
      Thread, :each_caller_location, 1, &-> (loc) { 3 }
    )
    assert_send_type(
      "(Integer, Integer) { (Thread::Backtrace::Location) -> Integer } -> nil",
      Thread, :each_caller_location, 1, 2, &-> (loc) { 3 }
    )
    assert_send_type(
      "(Integer, nil) { (Thread::Backtrace::Location) -> Integer } -> nil",
      Thread, :each_caller_location, 1, nil, &-> (loc) { 3 }
    )
    assert_send_type(
      "(Range[Integer]) { (Thread::Backtrace::Location) -> Integer } -> nil",
      Thread, :each_caller_location, 1..2, &-> (loc) { 3 }
    )
  end

  def test_list
    assert_send_type "() -> Array[Thread]", Thread, :list
  end

  def test_pass
    assert_send_type "() -> nil", Thread, :pass
  end
end

class ThreadTest < Test::Unit::TestCase
  include TestHelper

  testing "::Thread"

  def test_native_thread_id
    assert_send_type(
      "() -> Integer",
      Thread.current, :native_thread_id
    )

    assert_send_type "() -> nil", Thread.new{}.join, :native_thread_id
  end

  def test_key?
    th = Thread.new { Thread.current[:cat] = 'meow' }.join

    with_interned :cat do |key|
      assert_send_type "(interned) -> bool", th, :key?, key
    end
  end

  def test_fetch
    th = Thread.new { Thread.current[:cat] = 'meow' }.join
    assert_send_type "(Symbol) -> String", th, :fetch, :cat
    assert_send_type "(Symbol) { (Symbol) -> true } -> true", th, :fetch, :dog do true end
    assert_send_type "(Symbol, false) -> false", th, :fetch, :dog, false
  end

  def test_backtrace
    assert_send_type "() -> Array[String]",
                     Thread.current, :backtrace
    assert_send_type "(Integer) -> Array[String]",
                     Thread.current, :backtrace, 0
    assert_send_type "(Integer, Integer) -> Array[String]",
                     Thread.current, :backtrace, 0, 1
    assert_send_type "(Integer, nil) -> Array[String]",
                     Thread.current, :backtrace, 0, nil
    assert_send_type "(Range[Integer]) -> Array[String]",
                     Thread.current, :backtrace, 0..1
    assert_send_type "(Integer) -> nil",
                     Thread.current, :backtrace, 10000

    t = Thread.new {}
    t.join
    assert_send_type "() -> nil",
                     t, :backtrace
  end

  def test_backtrace_locations
    assert_send_type "() -> Array[Thread::Backtrace::Location]",
                     Thread.current, :backtrace_locations
    assert_send_type "(Integer) -> Array[Thread::Backtrace::Location]",
                     Thread.current, :backtrace_locations, 0
    assert_send_type "(Integer, Integer) -> Array[Thread::Backtrace::Location]",
                     Thread.current, :backtrace_locations, 0, 1
    assert_send_type "(Integer, nil) -> Array[Thread::Backtrace::Location]",
                     Thread.current, :backtrace_locations, 0, nil
    assert_send_type "(Range[Integer]) -> Array[Thread::Backtrace::Location]",
                     Thread.current, :backtrace_locations, 0..1
    assert_send_type "(Integer) -> nil",
                     Thread.current, :backtrace_locations, 10000

    t = Thread.new {}
    t.join
    assert_send_type "() -> nil",
                     t, :backtrace_locations
  end

  def test_raise
    t = Thread.new do
      begin
        sleep
      rescue
        retry
      end
    end
    t.report_on_exception = false

    assert_send_type "() -> nil",
                     t, :raise
    assert_send_type "(String) -> nil",
                     t, :raise, "Error!"
    assert_send_type "(singleton(StandardError)) -> nil",
                     t, :raise, StandardError
    assert_send_type "(StandardError) -> nil",
                     t, :raise, StandardError.new('Error!')
    assert_send_type "(singleton(StandardError), String) -> nil",
                     t, :raise, StandardError, 'Error!'
    assert_send_type "(singleton(StandardError), String, Array[String]) -> nil",
                     t, :raise, StandardError, 'Error!', caller

    if_ruby("3.4"..., skip: false) do
      assert_send_type "(singleton(StandardError), String, untyped) -> nil",
                       t, :raise, StandardError, 'Error!', nil
      assert_send_type "(singleton(StandardError), String, Array[Thread::Backtrace::Location]) -> nil",
                       t, :raise, StandardError, 'Error!', caller_locations
    end

    if_ruby("4.0"..., skip: false) do
      assert_send_type "(cause: Exception) -> nil",
                       t, :raise, cause: Exception.new
      assert_send_type "(String, cause: Exception) -> nil",
                       t, :raise, "Error!", cause: Exception.new
      assert_send_type "(Exception, cause: Exception) -> nil",
                       t, :raise, Exception.new, cause: Exception.new
    end

    assert_send_type "(singleton(StandardError), ToS) -> nil",
                     t, :raise, StandardError, ToS.new('Error!')
    assert_send_type "(singleton(ThreadTest::DataError), data: Integer) -> nil",
                     t, :raise, DataError, data: 42

    t.kill
  end

  class Sub < Thread
  end

  class DataError < StandardError
    def initialize(data) = super(data.inspect)
  end

  def test_kill
    assert_send_type "() -> ThreadTest::Sub", Sub.new{}, :kill
  end

  def test_exit
    assert_send_type "() -> ThreadTest::Sub", Sub.new{}, :exit
  end

  def test_terminate
    assert_send_type "() -> ThreadTest::Sub", Sub.new{}, :terminate
  end

  def test_join
    assert_send_type "() -> ThreadTest::Sub", Sub.new{}, :join
    assert_send_type "(0) -> Thread", Thread.new{}.join, :join, 0
    assert_send_type "(0) -> nil", Thread.new { sleep 10 }, :join, 0
  end

  def test_name
    assert_send_type "() -> nil", Thread.new{}.join, :name
    assert_send_type "() -> String", Thread.new{}.tap { _1.name = "foo" }.join, :name
  end

  def test_run
    assert_send_type "() -> ThreadTest::Sub", Sub.new{}, :run
  end

  def test_wakeup
    assert_send_type "() -> ThreadTest::Sub", Sub.new{}, :wakeup
  end

  def test_set_trace_func
    th = Thread.new { sleep }
    trace = proc { }

    assert_send_type "(Proc) -> Proc", th, :set_trace_func, trace
    assert_send_type "(nil) -> nil", th, :set_trace_func, nil
  ensure
    th&.set_trace_func(nil)
    th&.kill&.join
  end

  def test_priority_assign
    th = Thread.new { sleep }
    assert_send_type "(ToInt) -> untyped",
                     th, :priority=, ToInt.new(th.priority)
  ensure
    th&.kill&.join
  end
end
