require "test_helper"

class RBS::SubstitutionTest < Test::Unit::TestCase
  include TestHelper

  def test_apply_instance_type
    subst = RBS::Substitution.build([], [], instance_type: parse_type("::String"))

    assert_equal parse_type("::Array[::String]"), parse_type("::Array[instance]").sub(subst)
  end

  def test_apply_class_type
    subst = RBS::Substitution.build([], [], class_type: parse_type("singleton(::String)"))

    assert_equal parse_type("::Array[singleton(::String)]"), parse_type("::Array[class]").sub(subst)
    assert_equal parse_type("instance"), parse_type("instance").sub(subst)
  end

  def test_plus_instance_type
    s1 = RBS::Substitution.build([:A], [parse_type("::Integer")])
    s2 = RBS::Substitution.build([], [], instance_type: parse_type("::Array[A]", variables: [:A]))

    # (s1 + s2)[t] == s1[s2[t]]
    assert_equal parse_type("::Array[::Integer]"), parse_type("instance").sub(s1 + s2)
    assert_equal parse_type("::Array[::Integer]"), parse_type("instance").sub(s2).sub(s1)

    s3 = RBS::Substitution.build([], [], instance_type: parse_type("::String"))

    # The right side doesn't replace `instance`
    assert_equal parse_type("::String"), parse_type("instance").sub(s3 + s1)
  end

  def test_plus_class_type
    s1 = RBS::Substitution.build([:A], [parse_type("::Integer")])
    s2 = RBS::Substitution.build([], [], class_type: parse_type("::Array[A]", variables: [:A]))

    assert_equal parse_type("::Array[::Integer]"), parse_type("class").sub(s1 + s2)

    s3 = RBS::Substitution.build([], [], class_type: parse_type("singleton(::String)"))

    assert_equal parse_type("singleton(::String)"), parse_type("class").sub(s3 + s1)
  end

  def test_without
    subst = RBS::Substitution.build(
      [:A],
      [parse_type("::Integer")],
      instance_type: parse_type("::String"),
      class_type: parse_type("singleton(::String)")
    ).without(:A)

    assert_equal parse_type("A", variables: [:A]), parse_type("A", variables: [:A]).sub(subst)
    assert_equal parse_type("::String"), parse_type("instance").sub(subst)
    assert_equal parse_type("singleton(::String)"), parse_type("class").sub(subst)
  end

  def test_method_type_sub__upper_bound
    subst = RBS::Substitution.build([:T, :S], [parse_type("::Integer"), parse_type("::String")])

    assert_equal(
      parse_method_type("[S < ::Integer] (S) -> ::Integer"),
      parse_method_type("[S < T] (S) -> T", variables: [:T]).sub(subst)
    )
    assert_equal(
      parse_method_type("[S < ::Array[::Integer]] (S) -> ::Integer"),
      parse_method_type("[S < ::Array[T]] (S) -> T", variables: [:T]).sub(subst)
    )
  end
end
