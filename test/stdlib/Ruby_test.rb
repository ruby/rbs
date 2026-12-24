require_relative "test_helper"
require "resolv"

class RubyTest < Test::Unit::TestCase
  include TestHelper

  testing "::Ruby"

  def test_constants
    assert_const_type '::String', 'Ruby::COPYRIGHT'
    assert_const_type '::String', 'Ruby::DESCRIPTION'
    assert_const_type '::String', 'Ruby::ENGINE'
    assert_const_type '::String', 'Ruby::ENGINE_VERSION'
    assert_const_type '::Integer', 'Ruby::PATCHLEVEL'
    assert_const_type '::String', 'Ruby::PLATFORM'
    assert_const_type '::String', 'Ruby::RELEASE_DATE'
    assert_const_type '::String', 'Ruby::REVISION'
    assert_const_type '::String', 'Ruby::VERSION'
  end
end

class RubySourceRangeInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::Ruby::SourceRange"

  def test_absolute_path
    if_ruby("4.1"..) do
      assert_send_type  "() -> ::String",
                        proc{}.source_range, :absolute_path
      assert_send_type  "() -> nil",
                        eval("proc{}").source_range, :absolute_path
    end
  end

  def test_end_column
    if_ruby("4.1"..) do
      assert_send_type  "() -> ::Integer",
                        proc{}.source_range, :end_column
    end
  end

  def test_end_line
    if_ruby("4.1"..) do
      assert_send_type  "() -> ::Integer",
                        proc{}.source_range, :end_line
    end
  end

  def test_inspect
    if_ruby("4.1"..) do
      assert_send_type  "() -> ::String",
                        proc{}.source_range, :inspect
    end
  end

  def test_path
    if_ruby("4.1"..) do
      assert_send_type  "() -> ::String",
                        proc{}.source_range, :path
    end
  end

  def test_start_column
    if_ruby("4.1"..) do
      assert_send_type  "() -> ::Integer",
                        proc{}.source_range, :start_column
    end
  end

  def test_start_line
    if_ruby("4.1"..) do
      assert_send_type  "() -> ::Integer",
                        proc{}.source_range, :start_line
    end
  end
end

class RubyBoxSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::Ruby::Box)"

  def test_current
    assert_send_type  "() -> ::Ruby::Box?",
                      Ruby::Box, :current
  end

  def test_enabled?
    assert_send_type  "() -> bool",
                      Ruby::Box, :enabled?
  end
end
