require_relative "test_helper"

class RubyVM::AbstractSyntaxTreeSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::RubyVM::AbstractSyntaxTree)"

  def test_parse
    assert_send_type "(::String string, ?keep_script_lines: bool, ?error_tolerant: bool, ?keep_tokens: bool) -> ::RubyVM::AbstractSyntaxTree::Node",
                     RubyVM::AbstractSyntaxTree, :parse, "1 + 2"
  end

  def test_parse_file
    assert_send_type "(::String | ::_ToPath string, ?keep_script_lines: bool, ?error_tolerant: bool, ?keep_tokens: bool) -> ::RubyVM::AbstractSyntaxTree::Node",
                     RubyVM::AbstractSyntaxTree, :parse_file, __FILE__
  end

  def test_of
    return if RUBY_VERSION >= "3.4.0"
    assert_send_type "(::Proc | ::Method | ::UnboundMethod body, ?keep_script_lines: bool, ?error_tolerant: bool, ?keep_tokens: bool) -> ::RubyVM::AbstractSyntaxTree::Node?",
                     RubyVM::AbstractSyntaxTree, :of, method(:test_of)
  end

  def test_node_id_for_backtrace_location
    assert_send_type "(::Thread::Backtrace::Location backtrace_location) -> ::Integer",
                    RubyVM::AbstractSyntaxTree, :node_id_for_backtrace_location, caller_locations[0]
  end
end

class RubyVM::AbstractSyntaxTree::NodeTest < Test::Unit::TestCase
  include TestHelper

  testing "::RubyVM::AbstractSyntaxTree::Node"

  def test_type
    assert_send_type "() -> ::Symbol",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :type
  end

  def test_first_lineno
    assert_send_type "() -> ::Integer",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :first_lineno
  end

  def test_first_column
    assert_send_type "() -> ::Integer",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :first_column
  end

  def test_last_lineno
    assert_send_type "() -> ::Integer",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :last_lineno
  end

  def test_last_column
    assert_send_type "() -> ::Integer",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :last_column
  end

  if RUBY_VERSION >= '3.4'
    def test_locations
      assert_send_type "() -> ::Array[::RubyVM::AbstractSyntaxTree::Location]",
                      RubyVM::AbstractSyntaxTree.parse("1 + 2"), :locations
    end
  end

  def test_tokens
    assert_send_type "() -> ::Array[[ ::Integer, ::Symbol, ::String, [ ::Integer, ::Integer, ::Integer, ::Integer ] ]]?",
                    RubyVM::AbstractSyntaxTree.parse("1 + 2", keep_tokens: true), :tokens
  end

  def test_all_tokens
    assert_send_type "() -> ::Array[[ ::Integer, ::Symbol, ::String, [ ::Integer, ::Integer, ::Integer, ::Integer ] ]]?",
                    RubyVM::AbstractSyntaxTree.parse("1 + 2", keep_tokens: true), :all_tokens
  end

  def test_children
    assert_send_type "() -> ::Array[untyped]",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :children
  end
end

class RubyVM::YJITSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::RubyVM::YJIT)"

  def test_max_compile_time_ns
    omit "YJIT is not available" unless defined?(RubyVM::YJIT)

    if_ruby("4.1"..) do
      assert_send_type "() -> ::Integer",
                       RubyVM::YJIT, :max_compile_time_ns
    end
  end

  def test_max_compile_time_ns=
    omit "YJIT is not available" unless defined?(RubyVM::YJIT)

    if_ruby("4.1"..) do
      original = RubyVM::YJIT.max_compile_time_ns

      assert_send_type "(::Integer) -> ::Integer",
                       RubyVM::YJIT, :max_compile_time_ns=, original
      assert_send_type "(::ToInt) -> ::ToInt",
                       RubyVM::YJIT, :max_compile_time_ns=, ToInt.new(original)
    ensure
      RubyVM::YJIT.max_compile_time_ns = original if original
    end
  end

  def test_total_compile_time_ns
    omit "YJIT is not available" unless defined?(RubyVM::YJIT)

    if_ruby("4.1"..) do
      assert_send_type "() -> ::Integer",
                       RubyVM::YJIT, :total_compile_time_ns
    end
  end
end
