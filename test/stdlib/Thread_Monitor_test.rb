require_relative "test_helper"

class Thread::MonitorInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::Thread::Monitor"

  def test_enter
    if_ruby("4.1"..) do
      assert_send_type "() -> nil",
                       Thread::Monitor.new, :enter
    end
  end

  def test_exit
    if_ruby("4.1"..) do
      m = Thread::Monitor.new
      m.enter
      assert_send_type "() -> nil",
                       m, :exit
    end
  end

  def test_mon_check_owner
    if_ruby("4.1"..) do
      m = Thread::Monitor.new
      m.enter
      assert_send_type "() -> nil",
                       m, :mon_check_owner
    end
  end

  def test_mon_locked?
    if_ruby("4.1"..) do
      assert_send_type "() -> bool",
                       Thread::Monitor.new, :mon_locked?
    end
  end

  def test_mon_owned?
    if_ruby("4.1"..) do
      assert_send_type "() -> bool",
                       Thread::Monitor.new, :mon_owned?
    end
  end

  def test_new_cond
    if_ruby("4.1"..) do
      assert_send_type "() -> ::Thread::Monitor::ConditionVariable",
                       Thread::Monitor.new, :new_cond
    end
  end

  def test_synchronize
    if_ruby("4.1"..) do
      assert_send_type "() { () -> String } -> String",
                       Thread::Monitor.new, :synchronize do "foo" end
    end
  end

  def test_try_enter
    if_ruby("4.1"..) do
      assert_send_type "() -> bool",
                       Thread::Monitor.new, :try_enter
    end
  end

  def test_wait_for_cond
    if_ruby("4.1"..) do
      m = Thread::Monitor.new
      cv = Thread::ConditionVariable.new
      m.enter

      assert_send_type "(::Thread::ConditionVariable, ::Float) -> bool",
                       m, :wait_for_cond, cv, 0.01

      # The thread blocks until the main thread releases the monitor in wait_for_cond
      Thread.new { m.synchronize { cv.signal } }
      assert_send_type "(::Thread::ConditionVariable, nil) -> bool",
                       m, :wait_for_cond, cv, nil
    end
  end
end

class Thread::Monitor::ConditionVariableInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::Thread::Monitor::ConditionVariable"

  def test_broadcast
    if_ruby("4.1"..) do
      m, v = cond_var
      m.enter
      assert_send_type "() -> ::Thread::ConditionVariable",
                       v, :broadcast
    end
  end

  def test_signal
    if_ruby("4.1"..) do
      m, v = cond_var
      m.enter
      assert_send_type "() -> ::Thread::ConditionVariable",
                       v, :signal
    end
  end

  def test_wait
    if_ruby("4.1"..) do
      m, v = cond_var
      m.enter
      assert_send_type "(::Float) -> bool",
                       v, :wait, 0.01
    end
  end

  def test_wait_until
    if_ruby("4.1"..) do
      m, v = cond_var
      m.enter
      assert_send_type "() { () -> true } -> nil",
                       v, :wait_until do true end
    end
  end

  def test_wait_while
    if_ruby("4.1"..) do
      m, v = cond_var
      m.enter
      assert_send_type "() { () -> false } -> nil",
                       v, :wait_while do false end
    end
  end

  private

  def cond_var
    m = Thread::Monitor.new
    [m, m.new_cond]
  end
end
