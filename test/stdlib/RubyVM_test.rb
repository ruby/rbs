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

  def test_node_id
    assert_send_type "() -> ::Integer",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :node_id
  end

  def test_script_lines
    assert_send_type "() -> nil",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :script_lines
    assert_send_type "() -> ::Array[::String]",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2", keep_script_lines: true), :script_lines
  end

  def test_source
    assert_send_type "() -> nil",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2"), :source
    assert_send_type "() -> ::String",
                     RubyVM::AbstractSyntaxTree.parse("1 + 2", keep_script_lines: true), :source
  end
end

class RubyVM::YJITSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::RubyVM::YJIT)"

  def test_log
    omit "YJIT is not available" unless defined?(RubyVM::YJIT)

    assert_send_type "() -> ::Array[[::Time, ::String]]?",
                     RubyVM::YJIT, :log
  end

  def test_log_enabled?
    omit "YJIT is not available" unless defined?(RubyVM::YJIT)

    assert_send_type "() -> bool",
                     RubyVM::YJIT, :log_enabled?
  end

  def test_runtime_stats
    omit "YJIT is not available" unless defined?(RubyVM::YJIT)

    assert_send_type "() -> ::Hash[::Symbol, untyped]?",
                     RubyVM::YJIT, :runtime_stats
    assert_send_type "(::Symbol) -> untyped",
                     RubyVM::YJIT, :runtime_stats, :ratio_in_yjit
  end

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

class RubyVMSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::RubyVM)"

  def test_keep_script_lines
    assert_send_type "() -> bool",
                     RubyVM, :keep_script_lines
  end

  def test_keep_script_lines=
    original = RubyVM.keep_script_lines

    assert_send_type "(bool) -> bool",
                     RubyVM, :keep_script_lines=, original
  ensure
    RubyVM.keep_script_lines = original
  end

  def test_stat
    assert_send_type "() -> ::Hash[::Symbol, ::Integer]",
                     RubyVM, :stat
    assert_send_type "(::Hash[::Symbol, ::Integer]) -> ::Hash[::Symbol, ::Integer]",
                     RubyVM, :stat, {}
    assert_send_type "(::Symbol) -> ::Integer",
                     RubyVM, :stat, :constant_cache_misses
  end
end

class RubyVM::ZJITSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::RubyVM::ZJIT)"

  def test_enabled?
    omit "ZJIT is not available" unless defined?(RubyVM::ZJIT)

    assert_send_type "() -> bool",
                     RubyVM::ZJIT, :enabled?
  end

  def test_stats_enabled?
    omit "ZJIT is not available" unless defined?(RubyVM::ZJIT)

    assert_send_type "() -> bool",
                     RubyVM::ZJIT, :stats_enabled?
  end

  def test_stats
    omit "ZJIT is not available" unless defined?(RubyVM::ZJIT)

    assert_send_type "() -> ::Hash[::Symbol, untyped]?",
                     RubyVM::ZJIT, :stats
  end

  def test_stats_string
    omit "ZJIT is not available" unless defined?(RubyVM::ZJIT)

    assert_send_type "() -> ::String?",
                     RubyVM::ZJIT, :stats_string
  end

  def test_total_compile_time_ns
    omit "ZJIT is not available" unless defined?(RubyVM::ZJIT)

    if_ruby("4.1"..) do
      assert_send_type "() -> ::Integer",
                       RubyVM::ZJIT, :total_compile_time_ns
    end
  end

  def test_max_compile_time_ns
    omit "ZJIT is not available" unless defined?(RubyVM::ZJIT)

    if_ruby("4.1"..) do
      assert_send_type "() -> ::Integer",
                       RubyVM::ZJIT, :max_compile_time_ns
    end
  end
end
