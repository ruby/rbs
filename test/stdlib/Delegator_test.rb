require_relative "test_helper"
require "delegate"

class DelegateClassTest < Test::Unit::TestCase
  include TestHelper

  library "delegate"
  testing "::Object"

  def test_DelegateClass
    assert_send_type "(Class) -> Class",
                     Object.new, :DelegateClass, Array
    assert_send_type "(Class) { (Class) [self: Class] -> void } -> Class",
                     Object.new, :DelegateClass, Array do end
  end
end

class DelegatorSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "delegate"
  testing "singleton(::Delegator)"

  def test_VERSION
    assert_const_type "String", "Delegator::VERSION"
  end
end
