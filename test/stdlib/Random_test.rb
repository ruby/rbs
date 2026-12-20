require_relative "test_helper"

class RandomSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::Random)"

  def test_srand
    assert_send_type  "(?::Integer number) -> ::Integer",
                      Random, :srand
    assert_send_type  "(ToInt) -> ::Integer",
                      Random, :srand, ToInt.new(1234)
  end

  def test_rand
    assert_send_type  "() -> ::Float",
                      Random, :rand
    assert_send_type  "(::Integer | ::Range[::Integer] max) -> ::Integer",
                      Random, :rand, 100
    assert_send_type  "(::Float | ::Range[::Float] max) -> ::Float",
                      Random, :rand, 100.0
  end

  def test_new
    assert_send_type  "(?::Integer seed) -> ::Random",
                      Random, :new
  end

  def test_bytes
    assert_send_type  "(::Integer size) -> ::String",
                      Random, :bytes, 0
    assert_send_type  "(ToInt) -> ::String",
                      Random, :bytes, ToInt.new(0)
  end

  def test_seed
    assert_send_type "() -> ::Integer",
                     Random, :seed
  end

  def test_new_seed
    assert_send_type  "() -> ::Integer",
                      Random, :new_seed
  end

  def test_urandom
    assert_send_type  "(::Integer) -> ::String",
                      Random, :urandom, 0
    assert_send_type  "(ToInt) -> ::String",
                      Random, :urandom, ToInt.new(0)
  end

  def test_random_number
    assert_send_type "() -> ::Float",
                     Random, :random_number
    assert_send_type "(::Float) -> ::Float",
                     Random, :random_number, 100.0
    assert_send_type "(::Integer) -> ::Integer",
                     Random, :random_number, 100
    assert_send_type "(::Range[::Float]) -> ::Float",
                     Random, :random_number, 1.0..100.0
    assert_send_type "(::Range[::Integer]) -> ::Integer",
                     Random, :random_number, 1..100
  end
end

class RandomTest < Test::Unit::TestCase
  include TestHelper

  testing "::Random"

  def test_double_equal
    assert_send_type  "(untyped arg0) -> bool",
                      Random.new, :==, Random.new
  end

  def test_initialize
    assert_send_type  "() -> void",
                      Random.new, :initialize
    with_int(42) do |seed|
      assert_send_type  "(int seed) -> void",
                        Random.new, :initialize, seed
    end
  end

  def test_rand
    assert_send_type  "() -> ::Float",
                      Random.new, :rand
    assert_send_type  "(::Integer | ::Range[::Integer] max) -> ::Integer",
                      Random.new, :rand, 100
    assert_send_type  "(::Float | ::Range[::Float] max) -> ::Float",
                      Random.new, :rand, 100.0
  end

  def test_bytes
    assert_send_type  "(::Integer size) -> ::String",
                      Random.new, :bytes, 8
  end

  def test_seed
    assert_send_type  "() -> ::Integer",
                      Random.new, :seed
  end

  def test_random_number
    assert_send_type "() -> ::Float",
                     Random.new, :random_number
    assert_send_type "(::Float) -> ::Float",
                     Random.new, :random_number, 100.0
    assert_send_type "(::Integer) -> ::Integer",
                     Random.new, :random_number, 100
    assert_send_type "(::Range[::Float]) -> ::Float",
                     Random.new, :random_number, 1.0..100.0
    assert_send_type "(::Range[::Integer]) -> ::Integer",
                     Random.new, :random_number, 1..100
  end
end
