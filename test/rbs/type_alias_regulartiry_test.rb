require "test_helper"

class TypeAliasRegularityTest < Test::Unit::TestCase
  include RBS
  include TestHelper

  def test_validate
    SignatureManager.new do |manager|
      manager.add_file("foo.rbs", <<-EOF)
type foo = Integer

type bar[T] = [bar[T], T, bar[T]]
            | nil

type baz[T] = baz[bar[T]]
            | nil
      EOF

      manager.build do |env|
        validator = TypeAliasRegularity.validate(env: env)

        refute_operator validator, :nonregular?, RBS::TypeName.parse("::foo")
        refute_operator validator, :nonregular?, RBS::TypeName.parse("::bar")

        assert_operator validator, :nonregular?, RBS::TypeName.parse("::baz")
        assert_equal(
          parse_type("::baz[::bar[T]]", variables: [:T]),
          validator.nonregular?(RBS::TypeName.parse("::baz")).nonregular_type
        )
      end
    end
  end

  def test_validate_mutual
    SignatureManager.new do |manager|
      manager.add_file("foo.rbs", <<-EOF)
type foo[T] = bar[T]

type bar[T] = baz[String | T]

type baz[T] = foo[Array[T]]
      EOF

      manager.build do |env|
        validator = TypeAliasRegularity.validate(env: env)

        assert_operator validator, :nonregular?, RBS::TypeName.parse("::foo")
        assert_equal(
          parse_type("::foo[Array[::String | T]]", variables: [:T]),
          validator.nonregular?(RBS::TypeName.parse("::foo")).nonregular_type
        )
      end
    end
  end

  def test_validate__module_aliases
    SignatureManager.new do |manager|
      manager.add_file("foo.rbs", <<-EOF)
module Foo
end

module Bar = Foo

type Foo::foo = Integer

type Foo::bar[T] = [Foo::bar[T], T, Bar::bar[T]]
                 | nil

type Foo::baz[T] = Bar::baz[Foo::bar[T]]
                 | nil
      EOF

      manager.build do |env|
        validator = TypeAliasRegularity.validate(env: env)

        refute_operator validator, :nonregular?, RBS::TypeName.parse("::Foo::foo")
        refute_operator validator, :nonregular?, RBS::TypeName.parse("::Bar::foo")
        refute_operator validator, :nonregular?, RBS::TypeName.parse("::Foo::bar")
        refute_operator validator, :nonregular?, RBS::TypeName.parse("::Bar::bar")

        assert_operator validator, :nonregular?, RBS::TypeName.parse("::Foo::baz")
        assert_operator validator, :nonregular?, RBS::TypeName.parse("::Bar::baz")

        assert_equal(
          parse_type("::Foo::baz[::Foo::bar[T]]", variables: [:T]),
          validator.nonregular?(RBS::TypeName.parse("::Foo::baz")).nonregular_type
        )
      end
    end
  end

  def nonregular_types(*decls)
    SignatureManager.new do |manager|
      manager.add_file("foo.rbs", decls.join("\n"))

      manager.build do |env|
        validator = TypeAliasRegularity.validate(env: env)
        return validator.diagnostics.to_h {|name, diagnostic| [name.to_s, diagnostic.nonregular_type.to_s] }
      end
    end
  end

  def assert_nonregular_types(expected, *decls)
    decls.permutation do |ds|
      assert_equal expected, nonregular_types(*ds), ds.join("\n")
    end
  end

  def test_validate_mutual__order
    assert_nonregular_types(
      {},
      "type x[T] = y[T, Integer]",
      "type y[S, U] = [x[S], U] | nil"
    )

    assert_nonregular_types(
      {
        "::foo" => "::foo[[ ::String | T ]]",
        "::bar" => "::bar[[ ::String | T ]]",
        "::baz" => "::baz[::String | [ T ]]"
      },
      "type foo[T] = bar[T]",
      "type bar[T] = baz[String | T]",
      "type baz[T] = foo[[T]]"
    )
  end

  def test_validate__finite_arguments
    assert_nonregular_types({}, "type swap[S, T] = [S, swap[T, S]] | nil")
    assert_nonregular_types({}, "type foo[T] = [T, foo[Integer]] | nil")
    assert_nonregular_types({}, "type foo = [bar[Integer]] | nil", "type bar[T] = [foo, T]")
    assert_nonregular_types({}, "type foo[T] = [bar[foo[T]]] | nil", "type bar[T] = [T, bar[T]] | nil")
  end

  def test_validate__growing_arguments
    assert_nonregular_types(
      { "::foo" => "::foo[S?, T?]" },
      "type foo[S, T] = [S, foo[T, S?]] | nil"
    )

    assert_nonregular_types(
      { "::foo" => "::foo[^() { () [self: T] -> void } -> void]" },
      "type foo[T] = [T, foo[^() { () [self: T] -> void } -> void]] | nil"
    )
  end

  def test_validate__untyped
    assert_nonregular_types({}, "type foo[T] = [T, foo[untyped]] | nil")

    # `untyped` doesn't hide the other growing type argument
    assert_nonregular_types(
      { "::foo" => "::foo[T??]", "::bar" => "::bar[T??]", "::baz" => "::baz[T??]" },
      "type foo[T] = [bar[untyped], bar[T?]] | nil",
      "type bar[T] = [baz[untyped], baz[T?]]",
      "type baz[T] = [foo[T]]"
    )
  end
end
