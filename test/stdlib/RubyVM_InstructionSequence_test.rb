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

  def test_source_hash
    if_ruby("4.1"..) do
      assert_send_type "() -> ::Integer",
                       RubyVM::InstructionSequence.of(-> { }), :source_hash
    end
  end
end
