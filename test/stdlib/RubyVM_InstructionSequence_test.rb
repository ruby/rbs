require_relative "test_helper"

class RubyVM::InstructionSequenceSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::RubyVM::InstructionSequence)"

  def test_of
    assert_send_type "(::Method body) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :of, method(:test_of)
    assert_send_type "(::UnboundMethod body) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :of, self.class.instance_method(:test_of)
    assert_send_type "(::Proc body) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :of, -> { }
  end

  def test_compile
    assert_send_type "(::String) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile, "1 + 2"
    assert_send_type "(::String, ::String, ::String, ::Integer, ::Hash[::Symbol, untyped]) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile, "1 + 2", "a.rb", "/a.rb", 1, { peephole_optimization: false }
    assert_send_type "(::String, nil, nil, nil, bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile, "1 + 2", nil, nil, nil, false
    File.open(__FILE__) do |io|
      assert_send_type "(::File) -> ::RubyVM::InstructionSequence",
                       RubyVM::InstructionSequence, :compile, io
    end
    assert_send_type "(::String, frozen_string_literal: bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile, "1 + 2", frozen_string_literal: true
  end

  def test_new
    assert_send_type "(::String) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :new, "1 + 2"
    assert_send_type "(::String, frozen_string_literal: bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :new, "1 + 2", frozen_string_literal: true
  end

  def test_compile_prism
    assert_send_type "(::String) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_prism, "1 + 2"
    assert_send_type "(::String, frozen_string_literal: bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_prism, "1 + 2", frozen_string_literal: true
  end

  def test_compile_parsey
    assert_send_type "(::String) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_parsey, "1 + 2"
    assert_send_type "(::String, frozen_string_literal: bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_parsey, "1 + 2", frozen_string_literal: true
  end

  def test_compile_file
    assert_send_type "(::String) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_file, __FILE__
    assert_send_type "(::String, bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_file, __FILE__, true
    assert_send_type "(::String, frozen_string_literal: bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_file, __FILE__, frozen_string_literal: true
  end

  def test_compile_file_prism
    assert_send_type "(::String) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_file_prism, __FILE__
    assert_send_type "(::String, frozen_string_literal: bool) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :compile_file_prism, __FILE__, frozen_string_literal: true
  end

  def test_compile_option
    assert_send_type "() -> ::Hash[::Symbol, untyped]",
                     RubyVM::InstructionSequence, :compile_option
  end

  def test_compile_option=
    original = RubyVM::InstructionSequence.compile_option

    assert_send_type "(::Hash[::Symbol, untyped]) -> ::Hash[::Symbol, untyped]",
                     RubyVM::InstructionSequence, :compile_option=, original
  ensure
    RubyVM::InstructionSequence.compile_option = original
  end

  def test_disasm
    assert_send_type "(::Proc) -> ::String",
                     RubyVM::InstructionSequence, :disasm, -> { }
    assert_send_type "(::Method) -> nil",
                     RubyVM::InstructionSequence, :disasm, method(:puts)
    assert_send_type "(::Proc) -> ::String",
                     RubyVM::InstructionSequence, :disassemble, -> { }
  end

  def test_load_from_binary
    binary = RubyVM::InstructionSequence.compile("1 + 2").to_binary

    assert_send_type "(::String) -> ::RubyVM::InstructionSequence",
                     RubyVM::InstructionSequence, :load_from_binary, binary

    if_ruby("4.1"..) do
      assert_send_type "(::String, ::String) -> ::RubyVM::InstructionSequence",
                       RubyVM::InstructionSequence, :load_from_binary, binary, "a.rb"
      assert_send_type "(::String, ::String, ::String) -> ::RubyVM::InstructionSequence",
                       RubyVM::InstructionSequence, :load_from_binary, binary, "a.rb", "/a.rb"
    end
  end

  def test_load_from_binary_extra_data
    binary = RubyVM::InstructionSequence.compile("1 + 2").to_binary("extra")

    assert_send_type "(::String) -> ::String",
                     RubyVM::InstructionSequence, :load_from_binary_extra_data, binary
  end
end

class RubyVM::InstructionSequenceInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::RubyVM::InstructionSequence"

  def test_node_id
    if_ruby("4.1"..) do
      assert_send_type "() -> ::Integer",
                       RubyVM::InstructionSequence.of(-> { }), :node_id
    end
  end

  def test_to_binary
    assert_send_type "() -> ::String",
                     RubyVM::InstructionSequence.compile("1 + 2"), :to_binary
    assert_send_type "(::String) -> ::String",
                     RubyVM::InstructionSequence.compile("1 + 2"), :to_binary, "extra"
  end

  def test_syntax_tree
    if_ruby("4.1"..) do
      assert_send_type "() -> untyped",
                       RubyVM::InstructionSequence.of(-> { }), :syntax_tree
    end
  end

  def test_source_hash
    if_ruby("4.1"..) do
      assert_send_type "() -> ::Integer",
                       RubyVM::InstructionSequence.of(-> { }), :source_hash
    end
  end
end
