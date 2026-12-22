require "test_helper"

class RBS::DefinitionBuilderTest < Test::Unit::TestCase
  include TestHelper

  AST = RBS::AST
  Environment = RBS::Environment
  EnvironmentLoader = RBS::EnvironmentLoader
  Declarations = RBS::AST::Declarations
  TypeName = RBS::TypeName
  Namespace = RBS::Namespace
  DefinitionBuilder = RBS::DefinitionBuilder
  Definition = RBS::Definition
  BuiltinNames = RBS::BuiltinNames
  Types = RBS::Types
  InvalidTypeApplicationError = RBS::InvalidTypeApplicationError
  UnknownMethodAliasError = RBS::UnknownMethodAliasError
  InvalidVarianceAnnotationError = RBS::InvalidVarianceAnnotationError

  def assert_method_definition(method, types, accessibility: nil)
    assert_instance_of Definition::Method, method
    assert_equal types, method.method_types.map(&:to_s)
    assert_equal accessibility, method.accessibility if accessibility
    yield method.super if block_given?
  end

  def assert_ivar_definition(ivar, type)
    assert_instance_of Definition::Variable, ivar

    type = parse_type(type) if type.is_a?(String)
    assert_equal type, ivar.type
  end

  def test_build_interface_def_alias
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _I1[X]
  def i1: (X) -> String

  alias i2 i1
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_interface(type_name("::_I1")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::_I1"), definition.type_name
          assert_equal parse_type("::_I1[X]", variables: [:X]), definition.self_type
          assert_equal [:X], definition.type_params

          assert_equal Set[:i1, :i2], Set.new(definition.methods.keys)

          assert_method_definition definition.methods[:i1], ["(X) -> ::String"], accessibility: :public
          assert_method_definition definition.methods[:i2], ["(X) -> ::String"], accessibility: :public
        end
      end
    end
  end

  def test_build_interface_def_overload
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _I1[X]
  def i1: (X) -> String

  def i1: (X, Integer) -> String
        | ...
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_interface(type_name("::_I1")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::_I1"), definition.type_name
          assert_equal parse_type("::_I1[X]", variables: [:X]), definition.self_type
          assert_equal [:X], definition.type_params

          assert_equal Set[:i1], Set.new(definition.methods.keys)

          assert_method_definition definition.methods[:i1],
                                   ["(X, ::Integer) -> ::String", "(X) -> ::String"],
                                   accessibility: :public
        end
      end
    end
  end

  def test_build_interface_def_alias_overload
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _I1[X]
  def i1: (X) -> String

  alias i2 i1

  def i1: (X, Integer) -> String
        | ...

  def i2: (X, Symbol) -> String
        | ...
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_interface(type_name("::_I1")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::_I1"), definition.type_name
          assert_equal parse_type("::_I1[X]", variables: [:X]), definition.self_type
          assert_equal [:X], definition.type_params

          assert_equal Set[:i1, :i2], Set.new(definition.methods.keys)

          assert_method_definition definition.methods[:i1],
                                   ["(X, ::Integer) -> ::String", "(X) -> ::String"],
                                   accessibility: :public
          assert_method_definition definition.methods[:i2],
                                   ["(X, ::Symbol) -> ::String", "(X, ::Integer) -> ::String", "(X) -> ::String"],
                                   accessibility: :public
        end
      end
    end
  end

  def test_build_interface_include
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _I1[X]
  def i1: (X) -> String
end

interface _I2
  include _I1[String]

  def i2: () -> String
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_interface(type_name("::_I2")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::_I2"), definition.type_name
          assert_equal parse_type("::_I2"), definition.self_type
          assert_equal [], definition.type_params

          assert_equal Set[:i1, :i2], Set.new(definition.methods.keys)

          assert_method_definition definition.methods[:i1],
                                   ["(::String) -> ::String"],
                                   accessibility: :public
          assert_method_definition definition.methods[:i2],
                                   ["() -> ::String"],
                                   accessibility: :public
        end
      end
    end
  end

  def test_build_interface_include_alias_overload
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _I1[X]
  def i1: (X) -> String

  def i2: (X) -> String
end

interface _I2
  include _I1[String]

  def i1: () -> String
        | ...

  alias i3 i2
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_interface(type_name("::_I2")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::_I2"), definition.type_name
          assert_equal parse_type("::_I2"), definition.self_type
          assert_equal [], definition.type_params

          assert_equal Set[:i1, :i2, :i3], Set.new(definition.methods.keys)

          assert_method_definition definition.methods[:i1],
                                   ["() -> ::String", "(::String) -> ::String"],
                                   accessibility: :public
          assert_method_definition definition.methods[:i2],
                                   ["(::String) -> ::String"],
                                   accessibility: :public
          assert_method_definition definition.methods[:i3],
                                   ["(::String) -> ::String"],
                                   accessibility: :public
        end
      end
    end
  end

  def test_build_interface_error
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _I1
  def foo: () -> void | ...
end

interface _I2
  alias bar baz
end

interface _I3
  alias a b
  alias b c
  alias c a
end

interface _I4
  def foo: () -> void

  def foo: () -> void
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises(RBS::InvalidOverloadMethodError) do
          builder.build_interface(type_name("::_I1"))
        end

        assert_raises(RBS::UnknownMethodAliasError) do
          builder.build_interface(type_name("::_I2"))
        end

        assert_raises(RBS::RecursiveAliasDefinitionError) do
          builder.build_interface(type_name("::_I3"))
        end.tap do |error|
          assert_equal <<~DETAILED_MESSAGE, error.detailed_message if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::RecursiveAliasDefinitionError)

                alias a b
                ^^^^^^^^^
          DETAILED_MESSAGE
        end

        assert_raises(RBS::DuplicatedMethodDefinitionError) do
          builder.build_interface(type_name("::_I4"))
        end
      end
    end
  end

  def test_build_instance_module
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module Foo[X]
  @value: X
  def get: () -> X
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::Foo"), definition.type_name
          assert_equal parse_type("::Foo[X]", variables: [:X]), definition.self_type
          assert_equal [:X], definition.type_params

          assert_operator Set[:get], :subset?, Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:get], ["() -> X"], accessibility: :public

          assert_equal Set[:@value], Set.new(definition.instance_variables.keys)
          assert_ivar_definition definition.instance_variables[:@value], parse_type("X", variables: [:X])
        end
      end
    end
  end

  def test_build_instance_module_include_module
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module M1[X]
  @value: X
  def get: () -> X
end

module M2
  include M1[String]

  def get: (Integer) -> String
         | ...
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M2")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::M2"), definition.type_name
          assert_equal parse_type("::M2"), definition.self_type
          assert_equal [], definition.type_params

          assert_operator Set[:get], :subset?, Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:get], ["(::Integer) -> ::String", "() -> ::String"], accessibility: :public

          assert_equal Set[:@value], Set.new(definition.instance_variables.keys)
          assert_ivar_definition definition.instance_variables[:@value], "::String"
        end
      end
    end
  end

  def test_build_instance_module_include_generic_module_with_renamed_param
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module A[V]
  def n: () -> V
  def m: () -> V?
end

module B[U]
  include A[U]
end

class C
  include B[Integer]
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::C")).tap do |definition|
          assert_method_definition definition.methods[:n], ["() -> ::Integer"], accessibility: :public
          assert_method_definition definition.methods[:m], ["() -> ::Integer?"], accessibility: :public
        end
      end
    end
  end

  def test_build_instance_module_include_interface
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _I1[X]
  def get: () -> X
end

module M2
  include _I1[String]

  def get: (Integer) -> String
         | ...
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M2")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::M2"), definition.type_name
          assert_equal parse_type("::M2"), definition.self_type
          assert_equal [], definition.type_params

          assert_operator Set[:get], :subset?, Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:get], ["(::Integer) -> ::String", "() -> ::String"], accessibility: :public

          assert definition.methods[:get].defs.all? {|td| td.implemented_in == RBS::TypeName.parse("::M2") }
        end
      end
    end
  end

  def test_build_instance_module_self_types
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _StringConvertible
  def to_str: () -> String
end

module M : _StringConvertible
  alias inspect to_str
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::M"), definition.type_name
          assert_equal parse_type("::M"), definition.self_type
          assert_equal [], definition.type_params

          assert_equal Set[:to_str, :inspect], Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:to_str], ["() -> ::String"], accessibility: :public
          assert_method_definition definition.methods[:inspect], ["() -> ::String"], accessibility: :public
        end
      end
    end
  end

  def test_build_instance_module_self_types_type_param_alignment
    SignatureManager.new do |manager|
      manager.files[Pathname("a.rbs")] = <<EOF
interface _Reader[T]
  def read: () -> T
end

module M[A] : _Reader[A]
end
EOF
      manager.files[Pathname("b.rbs")] = <<EOF
module M[B] : _Reader[B]
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::M"), definition.type_name
          assert_equal [:A], definition.type_params

          # The self type from `b.rbs` is aligned to the primary declaration's type parameters
          assert_equal Set[:read], Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:read], ["() -> A"], accessibility: :public
        end
      end
    end
  end

  def test_build_instance_class_basic_object
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::BasicObject")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::BasicObject"), definition.type_name
          assert_equal parse_type("::BasicObject"), definition.self_type
          assert_equal [], definition.type_params

          assert_equal Set[:__id__, :initialize], Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:__id__], ["() -> ::Integer"], accessibility: :public
          assert_method_definition definition.methods[:initialize], ["() -> void"], accessibility: :private

          assert_empty definition.instance_variables
        end
      end
    end
  end

  def test_build_instance_class_inherit
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::Hello"), definition.type_name
          assert_equal parse_type("::Hello"), definition.self_type
          assert_equal [], definition.type_params

          assert_equal Set[:__id__, :initialize, :puts, :to_i, :respond_to_missing?], Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:__id__], ["() -> ::Integer"], accessibility: :public
          assert_method_definition definition.methods[:initialize], ["() -> void"], accessibility: :private
          assert_method_definition definition.methods[:puts], ["(*untyped) -> nil"], accessibility: :private
          assert_method_definition definition.methods[:to_i], ["() -> ::Integer"], accessibility: :public

          assert_empty definition.instance_variables
        end
      end
    end
  end

  def test_build_comment_attributes
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello
  # doc1
  %a{hello}
  def foo: () -> String
         | (Integer) -> String
end

class Hello
  # doc2
  %a{world}
  def foo: (String) -> String | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          foo = definition.methods[:foo]

          assert_nil foo.super_method
          assert_equal [parse_method_type("(::String) -> ::String"),
                        parse_method_type("() -> ::String"),
                        parse_method_type("(::Integer) -> ::String")], foo.method_types
          assert_equal type_name("::Hello"), foo.defined_in
          assert_equal type_name("::Hello"), foo.implemented_in
          assert_includes foo.annotations, AST::Annotation.new(string: "hello", location: nil)
          assert_includes foo.annotations, AST::Annotation.new(string: "world", location: nil)
          assert_includes foo.comments, AST::Comment.new(string: "doc1\n", location: nil)
          assert_includes foo.comments, AST::Comment.new(string: "doc2\n", location: nil)
        end
      end
    end
  end

  def test_build_comment_dedup
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello
  # doc1
  def foo: () -> String
         | (Integer) -> String
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          foo = definition.methods[:foo]

          assert_equal 1, foo.comments.size
        end
      end
    end
  end

  def test_build_instance_method_variance
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class A[out X, unchecked out Y]
  def foo: () -> X
  def bar: (X) -> void
  def baz: (Y) -> void
end

class B[in X, unchecked in Y]
  def foo: (X) -> void
  def bar: () -> X
  def baz: () -> Y
end

class C[Z]
  def foo: (Z) -> Z
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::A")) }
        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::B")) }

        builder.build_instance(type_name("::C"))
      end
    end
  end

  def test_build_interface_method_variance
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _A[out X, unchecked out Y]
  def foo: () -> X
  def bar: (X) -> void
  def baz: (Y) -> void
end

interface _B[in X, unchecked in Y]
  def foo: (X) -> void
  def bar: () -> X
  def baz: () -> Y
end

interface _C[Z]
  def foo: (Z) -> Z
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises(InvalidVarianceAnnotationError) { builder.build_interface(type_name("::_A")) }
        assert_raises(InvalidVarianceAnnotationError) { builder.build_interface(type_name("::_B")) }

        builder.build_interface(type_name("::_C"))
      end
    end
  end

  def test_variance_check_ancestors
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C[out X]
end

module M[out X]
end

interface _I[out X]
end

class Test0[out X]
end

class Test1[in X] < C[X]
end

class Test2[in X]
  include M[X]
end

class Test3[in X]
  include _I[X]
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Test0"))

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::Test1")) }.tap do |error|
          assert_equal :X, error.param.name
          assert_equal "C[X]", error.location.source
          assert_equal <<~DETAILED_MESSAGE, error.detailed_message if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::InvalidVarianceAnnotationError)

              class Test1[in X] < C[X]
                                  ^^^^
          DETAILED_MESSAGE
        end

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::Test2")) }.tap do |error|
          assert_equal :X, error.param.name
          assert_equal "include M[X]", error.location.source
          assert_equal <<~DETAILED_MESSAGE, error.detailed_message if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::InvalidVarianceAnnotationError)

                include M[X]
                ^^^^^^^^^^^^
          DETAILED_MESSAGE
        end

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::Test3")) }.tap do |error|
          assert_equal :X, error.param.name
          assert_equal "include _I[X]", error.location.source
          assert_equal <<~DETAILED_MESSAGE, error.detailed_message if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::InvalidVarianceAnnotationError)

                include _I[X]
                ^^^^^^^^^^^^^
          DETAILED_MESSAGE
        end
      end
    end
  end

  def test_variance_check_methods
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Test0[out X, in Y, Z]
  def foo: (Y, Z) -> [X, Z]

  attr_reader x: X
  attr_accessor z: Z
end

class Test1[out X]
  def foo: (X) -> void
end

class Test2[in X]
  attr_reader x: X
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Test0"))

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::Test1")) }.tap do |error|
          assert_equal :X, error.param.name
          assert_equal "(X) -> void", error.location.source
          assert_equal <<~DETAILED_MESSAGE, error.detailed_message if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::InvalidVarianceAnnotationError)

                def foo: (X) -> void
                         ^^^^^^^^^^^
          DETAILED_MESSAGE
        end

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::Test2")) }.tap do |error|
          assert_equal :X, error.param.name
          assert_equal "attr_reader x: X", error.location.source
          assert_equal <<~DETAILED_MESSAGE, error.detailed_message if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::InvalidVarianceAnnotationError)

                attr_reader x: X
                ^^^^^^^^^^^^^^^^
          DETAILED_MESSAGE
        end
      end
    end
  end

  def test_build_one_instance_variance_inheritance
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Base[out X]
end

class A[out X] < Base[X]
end

class B[in X] < Base[X]
end

class C[X] < Base[X]
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A"))
        builder.build_instance(type_name("::C"))

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::B")) }
      end
    end
  end

  def test_build_variance_validation
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
module M[out X]
end

class A[out X]
  include M[X]
end

class B[in X]
  include M[X]
end

class C[X]
  include M[X]
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A"))
        builder.build_instance(type_name("::C"))

        assert_raises(InvalidVarianceAnnotationError) { builder.build_instance(type_name("::B")) }
      end
    end
  end

  def test_build_one_singleton_methods
    SignatureManager.new do |manager|
      manager.files[Pathname("hello.rbs")] = <<EOF
class Hello
  def self.foo: () -> Hello

  def self.bar: () -> String
end

class Hello
  def self.bar: (Symbol) -> String | ...
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          definition.methods[:foo].tap do |method|
            assert_instance_of Definition::Method, method

            assert_equal [parse_method_type("() -> ::Hello")], method.method_types
            assert_equal type_name("::Hello"), method.defined_in
            assert_equal type_name("::Hello"), method.implemented_in
          end

          definition.methods[:bar].tap do |method|
            assert_instance_of Definition::Method, method

            assert_equal [parse_method_type("(::Symbol) -> ::String"), parse_method_type("() -> ::String")], method.method_types
            assert_equal type_name("::Hello"), method.defined_in
            assert_equal type_name("::Hello"), method.implemented_in
          end
        end
      end
    end
  end

  def test_build_one_singleton_extend_interface_methods
    SignatureManager.new do |manager|
      manager.files[Pathname("hello.rbs")] = <<EOF
interface _Helloable[A]
  def hello: () -> A
  def world: () -> A
end

class Hello
  extend _Helloable[Integer]
end

class Hello
  def self.world: (Symbol) -> Integer | ...
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          definition.methods[:hello].tap do |method|
            assert_instance_of Definition::Method, method

            assert_equal [parse_method_type("() -> ::Integer")], method.method_types
            assert_equal type_name("::_Helloable"), method.defined_in
            assert_equal type_name("::Hello"), method.implemented_in
          end

          definition.methods[:world].tap do |method|
            assert_instance_of Definition::Method, method

            assert_equal [parse_method_type("(::Symbol) -> ::Integer"), parse_method_type("() -> ::Integer")], method.method_types
            assert_equal type_name("::_Helloable"), method.defined_in
            assert_equal type_name("::Hello"), method.implemented_in
          end
        end
      end
    end
  end

  def test_build_one_singleton_variables
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello[A]
  @name: A
  @@count: Integer
  self.@email: String
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_equal [:@email].sort, definition.instance_variables.keys.sort
          definition.instance_variables[:@email].yield_self do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::String"), variable.type
          end

          assert_equal [:@@count].sort, definition.class_variables.keys.sort
          definition.class_variables[:@@count].yield_self do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::Integer"), variable.type
          end
        end
      end
    end
  end

  def test_build_instance
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(BuiltinNames::Object.name).yield_self do |definition|
          assert_equal Set.new([:__id__, :initialize, :puts, :respond_to_missing?, :to_i]), Set.new(definition.methods.keys)

          definition.methods[:__id__].yield_self do |method|
            assert_method_definition method, ["() -> ::Integer"], accessibility: :public
          end

          definition.methods[:initialize].yield_self do |method|
            assert_method_definition method, ["() -> void"], accessibility: :private
          end

          definition.methods[:puts].yield_self do |method|
            assert_method_definition method, ["(*untyped) -> nil"], accessibility: :private
          end

          definition.methods[:respond_to_missing?].yield_self do |method|
            assert_method_definition method, ["(::Symbol, bool) -> bool"], accessibility: :private
          end
        end
      end
    end
  end

  def test_build_instance_variables
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello[A]
  @name: A
  @@email: String
end

class Foo < Hello[String]
end

class Bar < Foo
  @name: String
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Bar")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_equal [:@name].sort, definition.instance_variables.keys.sort
          definition.instance_variables[:@name].yield_self do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::String"), variable.type
            assert_equal type_name("::Bar"), variable.declared_in
            assert_equal type_name("::Hello"), variable.parent_variable.declared_in
          end

          assert_equal [:@@email].sort, definition.class_variables.keys.sort
          definition.class_variables[:@@email].yield_self do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::String"), variable.type
            assert_equal type_name("::Hello"), variable.declared_in
          end
        end
      end
    end
  end

  def test_build_singleton
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(BuiltinNames::BasicObject.name).yield_self do |definition|
          assert_equal ["() -> ::BasicObject"], definition.methods[:new].method_types.map {|x| x.to_s }
        end

        builder.build_singleton(BuiltinNames::String.name).yield_self do |definition|
          assert_equal ["() -> ::String"], definition.methods[:new].method_types.map {|x| x.to_s }
        end
      end
    end
  end

  def test_build_singleton_instance_with_class_instance
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  def self?.foo: (instance) -> class
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(RBS::TypeName.parse("::Hello")).tap do |definition|
          assert_equal ["(instance) -> class"], definition.methods[:foo].method_types.map(&:to_s)
        end

        builder.build_singleton(RBS::TypeName.parse("::Hello")).tap do |definition|
          assert_equal ["(instance) -> class"], definition.methods[:foo].method_types.map(&:to_s)
        end
      end
    end
  end

  def test_build_singleton_variables
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  self.@name: Integer
  @@email: String
end

class Foo < Hello
end

class Bar < Foo
  self.@name: String
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::Bar")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_equal [:@name].sort, definition.instance_variables.keys.sort
          definition.instance_variables[:@name].yield_self do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::String"), variable.type
            assert_equal type_name("::Bar"), variable.declared_in
            assert_equal type_name("::Hello"), variable.parent_variable.declared_in
          end

          assert_equal [:@@email].sort, definition.class_variables.keys.sort
          definition.class_variables[:@@email].yield_self do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::String"), variable.type
            assert_equal type_name("::Hello"), variable.declared_in
          end
        end
      end
    end
  end

  def test_build_alias
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  def foo: (String) -> void
  alias bar foo
end

interface _World
  def hello: () -> bool
  alias world hello
end

class Error
  alias self.xxx self.yyy
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:foo], ["(::String) -> void"]
          assert_method_definition definition.methods[:bar], ["(::String) -> void"]
        end

        builder.build_interface(type_name("::_World")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:hello], ["() -> bool"]
          assert_method_definition definition.methods[:world], ["() -> bool"]
        end

        assert_raises UnknownMethodAliasError do
          builder.build_singleton(type_name("::Error"))
        end.tap do |error|
          assert_equal error.detailed_message, <<~DETAILED_MESSAGE if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::UnknownMethodAliasError)

                alias self.xxx self.yyy
                ^^^^^^^^^^^^^^^^^^^^^^^
          DETAILED_MESSAGE
        end
      end
    end
  end

  def test_build_one_module_instance
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _Each[A, B]
  def each: { (A) -> void } -> B
end

module Enumerable2[X, Y] : _Each[X, Y]
  def count: -> Integer
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Enumerable2")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_equal [:count, :each], definition.methods.keys.sort
          assert_method_definition definition.methods[:count], ["() -> ::Integer"]
          assert_method_definition definition.methods[:each], ["() { (X) -> void } -> Y"]
        end
      end
    end
  end

  def test_build_singleton_module
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _Each[A, B]
  def each: { (A) -> void } -> B
end

module Enumerable2[X, Y] : _Each[X, Y]
  def count: -> Integer
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::Enumerable2")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_equal [:__id__, :initialize, :puts, :respond_to_missing?, :to_i], definition.methods.keys.sort
          assert_method_definition definition.methods[:__id__], ["() -> ::Integer"]
          assert_method_definition definition.methods[:initialize], ["() -> void"]
          assert_method_definition definition.methods[:puts], ["(*untyped) -> nil"]
          assert_method_definition definition.methods[:respond_to_missing?], ["(::Symbol, bool) -> bool"]
        end
      end
    end
  end

  def test_attributes
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  attr_reader instance_reader: String
  attr_writer instance_writer(@writer): Integer
  attr_accessor instance_accessor(): Symbol
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:instance_reader], ["() -> ::String"]
          assert_equal definition.methods[:instance_reader].method_types.first.location.source, "attr_reader instance_reader: String"
          assert_ivar_definition definition.instance_variables[:@instance_reader], "::String"

          assert_method_definition definition.methods[:instance_writer=], ["(::Integer instance_writer) -> ::Integer"]
          assert_equal definition.methods[:instance_writer=].method_types.first.location.source, "attr_writer instance_writer(@writer): Integer"
          assert_ivar_definition definition.instance_variables[:@writer], "::Integer"

          assert_method_definition definition.methods[:instance_accessor], ["() -> ::Symbol"]
          assert_equal definition.methods[:instance_accessor].method_types.first.location.source, "attr_accessor instance_accessor(): Symbol"
          assert_method_definition definition.methods[:instance_accessor=], ["(::Symbol instance_accessor) -> ::Symbol"]
          assert_equal definition.methods[:instance_accessor=].method_types.first.location.source, "attr_accessor instance_accessor(): Symbol"
          assert_nil definition.instance_variables[:@instance_accessor]
        end
      end
    end
  end

  def test_singleton_attributes
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  attr_reader self.reader: String
  attr_writer self.writer(@writer): Integer
  attr_accessor self.accessor(): Symbol
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:reader], ["() -> ::String"]
          assert_equal definition.methods[:reader].method_types.first.location.source, "attr_reader self.reader: String"
          assert_ivar_definition definition.instance_variables[:@reader], "::String"

          assert_method_definition definition.methods[:writer=], ["(::Integer writer) -> ::Integer"]
          assert_equal definition.methods[:writer=].method_types.first.location.source, "attr_writer self.writer(@writer): Integer"
          assert_ivar_definition definition.instance_variables[:@writer], "::Integer"

          assert_method_definition definition.methods[:accessor], ["() -> ::Symbol"]
          assert_equal definition.methods[:accessor].method_types.first.location.source, "attr_accessor self.accessor(): Symbol"
          assert_method_definition definition.methods[:accessor=], ["(::Symbol accessor) -> ::Symbol"]
          assert_equal definition.methods[:accessor=].method_types.first.location.source, "attr_accessor self.accessor(): Symbol"
          assert_nil definition.instance_variables[:@accessor]
        end
      end
    end
  end

  def test_initialize_new
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  public

  def initialize: (String) -> void
  def initialize_copy: (self) -> self
  def initialize_clone: (self) -> self
  def initialize_dup: (self) -> self
  def respond_to_missing?: () -> bool

  def self.initialize: (String) -> void
  def self.initialize_copy: (self) -> self
  def self.initialize_clone: (self) -> self
  def self.initialize_dup: (self) -> self
  def self.respond_to_missing?: () -> bool
end

class DirectPublic
  public def initialize: () -> void
  public def initialize_copy: (self) -> self
  public def initialize_clone: (self) -> self
  public def initialize_dup: (self) -> self
  public def respond_to_missing?: () -> bool
end

class SelfInInitialize
  def initialize: () { (self, class, instance) -> void } -> void
end

class SelfInInitializeWithTypeParams[T]
  def initialize: () { (self, class, instance) -> T } -> void
end

class InheritedSelfInInitialize < SelfInInitialize
  def initialize: () { (self, class, instance) -> void } -> void
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:initialize], ["(::String) -> void"], accessibility: :private
          assert_method_definition definition.methods[:initialize_copy], ["(self) -> self"], accessibility: :private
          assert_method_definition definition.methods[:initialize_clone], ["(self) -> self"], accessibility: :private
          assert_method_definition definition.methods[:initialize_dup], ["(self) -> self"], accessibility: :private
          assert_method_definition definition.methods[:respond_to_missing?], ["() -> bool"], accessibility: :private
        end

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:new], ["(::String) -> ::Hello"], accessibility: :public
          assert_method_definition definition.methods[:initialize], ["(::String) -> void"], accessibility: :public
          assert_method_definition definition.methods[:initialize_copy], ["(self) -> self"], accessibility: :public
          assert_method_definition definition.methods[:initialize_clone], ["(self) -> self"], accessibility: :public
          assert_method_definition definition.methods[:initialize_dup], ["(self) -> self"], accessibility: :public
          assert_method_definition definition.methods[:respond_to_missing?], ["() -> bool"], accessibility: :public
        end

        builder.build_instance(type_name("::DirectPublic")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:initialize], ["() -> void"], accessibility: :public
          assert_method_definition definition.methods[:initialize_copy], ["(self) -> self"], accessibility: :public
          assert_method_definition definition.methods[:initialize_clone], ["(self) -> self"], accessibility: :public
          assert_method_definition definition.methods[:initialize_dup], ["(self) -> self"], accessibility: :public
          assert_method_definition definition.methods[:respond_to_missing?], ["() -> bool"], accessibility: :public
        end

        builder.build_singleton(type_name("::SelfInInitialize")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:new], ["() { (::SelfInInitialize, class, instance) -> void } -> ::SelfInInitialize"], accessibility: :public
        end

        builder.build_singleton(type_name("::SelfInInitializeWithTypeParams")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:new], ["[T] () { (::SelfInInitializeWithTypeParams[T], class, instance) -> T } -> ::SelfInInitializeWithTypeParams[T]"], accessibility: :public
        end

        builder.build_singleton(type_name("::InheritedSelfInInitialize")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:new], ["() { (::InheritedSelfInInitialize, class, instance) -> void } -> ::InheritedSelfInInitialize"], accessibility: :public
        end
      end
    end
  end

  def test_initialize_new_override
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class C0
  def initialize: (Integer) -> void
end

class C1 < C0
  def self.new: (String) -> untyped
end

class C2 < C1
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::C0")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:new], ["(::Integer) -> ::C0"]
        end

        builder.build_singleton(type_name("::C1")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:new], ["(::String) -> untyped"]
        end

        builder.build_singleton(type_name("::C2")).tap do |definition|
          assert_instance_of Definition, definition
          assert_method_definition definition.methods[:new], ["(::String) -> untyped"]
        end
      end
    end
  end

  def test_initialize_new_no_module
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module M
  def initialize: (Integer) -> void
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::M")).tap do |definition|
          assert_instance_of Definition, definition

          refute_operator definition.methods, :key?, :new
        end
      end
    end
  end

  def test_initialize_new_without_class_new
    SignatureManager.new do |manager|
      manager.files[Pathname("builtin.rbs")] = <<EOF
class BasicObject
end

class Object < BasicObject
end

class Module
end

class Class < Module
end
EOF
      manager.files[Pathname("foo.rbs")] = <<EOF
class C
  def initialize: (Integer) -> void
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::C")).tap do |definition|
          assert_instance_of Definition, definition

          refute_operator definition.methods, :key?, :new
        end
      end
    end
  end

  def test_initialize_new_class_singleton_new
    SignatureManager.new do |manager|
      manager.files[Pathname("builtin.rbs")] = <<EOF
class BasicObject
end

class Object < BasicObject
end

class Module
  def initialize: () -> void
end

class Class < Module
  def self.new: (?Class) -> Class

  def new: () -> untyped
end
EOF
      manager.files[Pathname("foo.rbs")] = <<EOF
class C
  def initialize: (Object) -> void
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::Class")).tap do |definition|
          assert_method_definition definition.methods[:new], ["(?::Class) -> ::Class"]
        end

        builder.build_singleton(type_name("::C")).tap do |definition|
          assert_method_definition definition.methods[:new], ["(::Object) -> ::C"]
        end
      end
    end
  end

  def test_initialize_new_generic
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello[A]
  def initialize: [X] () { (X) -> A } -> void
  def get: () -> A
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:initialize], ["[X] () { (X) -> A } -> void"]
        end

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:new], ["[A, X] () { (X) -> A } -> ::Hello[A]"]
        end
      end
    end
  end

  def test_initialize_new_generic_empty
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello[A]
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:initialize], ["() -> void"]
        end

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:new], ["[A] () -> ::Hello[A]"]
        end
      end
    end
  end

  def test_initialize_new_generic_rename
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello[A]
  def initialize: [A] (A) { (A) -> void } -> void
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:initialize], ["[A] (A) { (A) -> void } -> void"]
        end

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          definition.methods[:new].tap do |method|
            assert_instance_of Definition::Method, method

            assert_equal 1, method.method_types.size
            # [A, A@1] (A@1) { (A@1) -> void } -> ::Hello[A]
            assert_match(/\A\[A, A@(\d+)\] \(A@\1\) { \(A@\1\) -> void } -> ::Hello\[A\]\Z/, method.method_types[0].to_s)
          end
        end
      end
    end
  end

  def test_build_alias_forward
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  alias foo bar
  def bar: () -> Integer

  alias self.hoge self.huga
  def self.huga: () -> void
end

interface _Person
  alias first_name name
  def name: () -> String
end
EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:foo], ["() -> ::Integer"]
        end

        builder.build_singleton(type_name("::Hello")).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:hoge], ["() -> void"]
        end

        interface_name = type_name("::_Person")
        builder.build_interface(interface_name).yield_self do |definition|
          assert_instance_of Definition, definition

          assert_method_definition definition.methods[:first_name], ["() -> ::String"]
        end
      end
    end
  end

  def test_definition_method_type_def
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello
  # doc1
  %a{hello}
  def foo: () -> String
         | (Integer) -> String
end

class Hello
  # doc2
  %a{world}
  def foo: (String) -> String | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          foo = definition.methods[:foo]

          assert_nil foo.super_method
          assert_equal [parse_method_type("(::String) -> ::String"),
                        parse_method_type("() -> ::String"),
                        parse_method_type("(::Integer) -> ::String")], foo.method_types
          assert_equal type_name("::Hello"), foo.defined_in
          assert_equal type_name("::Hello"), foo.implemented_in
          assert_includes foo.annotations, AST::Annotation.new(string: "hello", location: nil)
          assert_includes foo.annotations, AST::Annotation.new(string: "world", location: nil)
          assert_includes foo.comments, AST::Comment.new(string: "doc1\n", location: nil)
          assert_includes foo.comments, AST::Comment.new(string: "doc2\n", location: nil)

          assert_equal 3, foo.defs.size

          foo.defs[0].tap do |defn|
            assert_equal parse_method_type("(::String) -> ::String"), defn.type
            assert_equal "doc2\n", defn.comment.string
            assert_equal ["hello", "world"], defn.each_annotation.map(&:string)
            assert_equal type_name("::Hello"), defn.defined_in
            assert_equal type_name("::Hello"), defn.implemented_in
          end

          foo.defs[1].tap do |defn|
            assert_equal parse_method_type("() -> ::String"), defn.type
            assert_equal "doc1\n", defn.comment.string
            assert_equal ["hello", "world"], defn.each_annotation.map(&:string)
            assert_equal type_name("::Hello"), defn.defined_in
            assert_equal type_name("::Hello"), defn.implemented_in
          end

          foo.defs[2].tap do |defn|
            assert_equal parse_method_type("(::Integer) -> ::String"), defn.type
            assert_equal "doc1\n", defn.comment.string
            assert_equal ["hello", "world"], defn.each_annotation.map(&:string)
            assert_equal type_name("::Hello"), defn.defined_in
            assert_equal type_name("::Hello"), defn.implemented_in
          end
        end
      end
    end
  end

  def test_definition_method_type_def_interface
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _Hello
  # _Hello#foo
  %a{_Hello#foo}
  def foo: () -> String
end

class Hello
  include _Hello

  # Hello#foo
  %a{Hello#foo}
  def foo: (Integer) -> String | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          foo = definition.methods[:foo]

          assert_nil foo.super_method
          assert_equal [parse_method_type("(::Integer) -> ::String"),
                        parse_method_type("() -> ::String")], foo.method_types

          assert_equal 2, foo.defs.size

          foo.defs[0].tap do |defn|
            assert_equal parse_method_type("(::Integer) -> ::String"), defn.type
            assert_equal "Hello#foo\n", defn.comment.string
            assert_equal ["_Hello#foo", "Hello#foo"], defn.each_annotation.map(&:string)
            assert_equal type_name("::Hello"), defn.defined_in
            assert_equal type_name("::Hello"), defn.implemented_in
          end

          foo.defs[1].tap do |defn|
            assert_equal parse_method_type("() -> ::String"), defn.type
            assert_equal "_Hello#foo\n", defn.comment.string
            assert_equal ["_Hello#foo", "Hello#foo"], defn.each_annotation.map(&:string)
            assert_equal type_name("::_Hello"), defn.defined_in
            assert_equal type_name("::Hello"), defn.implemented_in
          end
        end
      end
    end
  end

  def test_build_with_unknown_super_class
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class A < B
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        error = assert_raises RBS::NoSuperclassFoundError do
          builder.build_instance(type_name("::A"))
        end
        assert_equal type_name("B"), error.type_name

        assert_raises RBS::NoSuperclassFoundError do
          builder.build_singleton(type_name("::A"))
        end
      end
    end
  end

  def test_build_with_unresolved_super_class_with_same_name_at_top_level
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
# `Foo` in `Outer` is `::Outer::Foo`, which has no `Bar`
module Outer
  class Foo
  end

  class A < Foo::Bar
  end
end

# `::Foo` has it, but it is not the `Foo` that `Outer::A` refers to
class Foo
  class Bar
  end
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        error = assert_raises RBS::NoSuperclassFoundError do
          builder.build_instance(type_name("::Outer::A"))
        end
        assert_equal type_name("Foo::Bar"), error.type_name

        error = assert_raises RBS::NoSuperclassFoundError do
          builder.build_singleton(type_name("::Outer::A"))
        end
        assert_equal type_name("Foo::Bar"), error.type_name
      end
    end
  end

  def test_build_instance_with_unknown_mixin
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class A
  include _Foo
end

class C
  extend Bar
end

class D
  prepend Baz
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises RBS::NoMixinFoundError do
          builder.build_instance(type_name("::A"))
        end.tap do |error|
          assert_equal type_name("_Foo"), error.type_name
          assert_instance_of RBS::AST::Members::Include, error.member
        end

        assert_raises RBS::NoMixinFoundError do
          builder.build_singleton(type_name("::C"))
        end.tap do |error|
          assert_equal type_name("Bar"), error.type_name
        end

        assert_raises RBS::NoMixinFoundError do
          builder.build_instance(type_name("::D"))
        end.tap do |error|
          assert_equal type_name("Baz"), error.type_name
        end
      end
    end
  end

  def test_build_absent_namespace
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello::World
end

interface Hello::_World
end

type Hello::world = 30
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises RBS::NoTypeFoundError do
          builder.build_instance(type_name("::Hello::World"))
        end

        assert_raises RBS::NoTypeFoundError do
          builder.build_singleton(type_name("::Hello::World"))
        end

        assert_raises RBS::NoTypeFoundError do
          builder.build_interface(type_name("::Hello::_World"))
        end

        assert_raises RBS::NoTypeFoundError do
          builder.expand_alias(type_name("::Hello::world"))
        end
      end
    end
  end

  def test_definition_method_type_def_overload_from_super
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class World
  def foo: () -> String
end

class Hello < World
  def foo: (Integer) -> String | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          foo = definition.methods[:foo]
          assert_equal ["(::Integer) -> ::String", "() -> ::String"], foo.method_types.map(&:to_s)
        end
      end
    end
  end

  def test_definition_method_type_def_overload_from_super_no_super
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello
  def foo: (Integer) -> String | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises RBS::InvalidOverloadMethodError do
          builder.build_instance(type_name("::Hello"))
        end.tap do |error|
          assert_equal error.detailed_message, <<~DETAILED_MESSAGE if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::InvalidOverloadMethodError)

                def foo: (Integer) -> String | ...
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
          DETAILED_MESSAGE
        end
      end
    end
  end

  def test_definition_singleton_method_type_def_overload_from_super_no_super
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello
  def self.foo: (Integer) -> String | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises RBS::InvalidOverloadMethodError do
          builder.build_singleton(type_name("::Hello"))
        end.tap do |error|
          assert_equal :singleton, error.kind
          assert_include error.message, "Invalid method overloading: ::Hello.foo"
        end
      end
    end
  end

  def test_new_from_included_initialize
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello
  include World
end

module World
  def initialize: (String, Integer) -> void
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hello")).tap do |definition|
          initialize = definition.methods[:initialize]
          assert_equal ["(::String, ::Integer) -> void"], initialize.method_types.map(&:to_s)
        end

        builder.build_singleton(type_name("::Hello")).tap do |definition|
          new = definition.methods[:new]
          assert_equal ["(::String, ::Integer) -> ::Hello"], new.method_types.map(&:to_s)
        end
      end
    end
  end

  def test_definition_variance_initialize
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Hello[out T]
  def get: () -> T

  def initialize: (T value) -> void
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)
        builder.build_instance(type_name("::Hello"))
      end
    end
  end

  def test_overload_super_method
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C1
  def f: () -> void

  def f: () -> Integer | ...
end

module M2
  def f: () -> String
end

class C2
  include M2
  def f: () -> Integer | ...
end

interface _I3
  def f: () -> String
end

class C3
  include _I3

  def f: () -> Integer | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::C1")).tap do |definition|
          assert_instance_of Definition, definition

          definition.methods[:f].tap do |f|
            assert_instance_of Definition::Method, f
            assert_nil f.super_method
          end
        end

        builder.build_instance(type_name("::C2")).tap do |definition|
          assert_instance_of Definition, definition

          definition.methods[:f].tap do |f|
            assert_instance_of Definition::Method, f
            refute_nil f.super_method
            assert_equal type_name("::M2"), f.super_method.defined_in
          end
        end

        builder.build_instance(type_name("::C3")).tap do |definition|
          assert_instance_of Definition, definition

          definition.methods[:f].tap do |f|
            assert_instance_of Definition::Method, f
            assert_nil f.super_method
          end
        end
      end
    end
  end

  def test_duplicated_methods_from_interfaces
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def foo: () -> void
end

interface _I2
  def foo: () -> String
end

class Hello
  include _I1
  include _I2
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises RBS::DuplicatedInterfaceMethodDefinitionError do
          builder.build_instance(type_name("::Hello"))
        end.tap do |error|
          assert_equal error.detailed_message, <<~DETAILED_MESSAGE if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::DuplicatedInterfaceMethodDefinitionError)

                include _I2
                ^^^^^^^^^^^
          DETAILED_MESSAGE
        end
      end
    end
  end

  def test_duplicated_methods_from_interfaces2
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def foo: () -> void
end

class Hello
  include _I1

  def foo: () -> String
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises RBS::DuplicatedMethodDefinitionError do
          builder.build_instance(type_name("::Hello"))
        end.tap do |error|
          assert_equal error.detailed_message, <<~DETAILED_MESSAGE if Exception.method_defined?(:detailed_message)
            #{error.message} (RBS::DuplicatedMethodDefinitionError)

                def foo: () -> String
                ^^^^^^^^^^^^^^^^^^^^^
          DETAILED_MESSAGE
        end
      end
    end
  end

  def test_include_interface_super
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def foo: () -> void
end

class C0
  include _I1
end

class C1
  def foo: () -> void
end

class C2 < C1
  include _I1
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::C0")).tap do |defn|
          defn.methods[:foo].tap do |foo|
            assert_equal type_name("::_I1"), foo.defined_in
            assert_equal type_name("::C0"), foo.implemented_in
            assert_nil foo.super_method
          end
        end

        builder.build_instance(type_name("::C2")).tap do |defn|
          defn.methods[:foo].tap do |foo|
            assert_equal type_name("::_I1"), foo.defined_in
            assert_equal type_name("::C2"), foo.implemented_in
            assert_equal type_name("::C1"), foo.super_method.defined_in
          end
        end
      end
    end
  end

  def test_interface_alias
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def foo: () -> void
end

class C0
  include _I1

  alias bar foo
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::C0")).tap do |defn|
          defn.methods[:bar].tap do |bar|
            assert_equal defn.methods[:foo], bar.alias_of
            assert_equal type_name("::C0"), bar.defined_in
            assert_equal type_name("::C0"), bar.implemented_in
            assert_nil bar.super_method
          end
        end
      end
    end
  end

  def test_self_type_interface_methods
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def a: () -> void
end

module M0 : _I1
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M0")).tap do |defn|
          defn.methods[:a].tap do |a|
            assert_equal type_name("::_I1"), a.defined_in
            assert_nil a.implemented_in
            assert_nil a.super_method
          end
        end
      end
    end
  end

  def test_self_type_interface_methods_error
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def a: () -> void
end

module M0 : _I1
  def a: (Integer) -> String
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M0")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_equal type_name("::M0"), a.defined_in
            assert_equal type_name("::M0"), a.implemented_in
            assert_equal type_name("::_I1"), a.super_method.defined_in
          end
        end
      end
    end
  end

  def test_self_type_interface_methods_error2
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def a: () -> void
end

interface _I2
  def a: () -> Integer
end

module M0 : _I1, _I2
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M0")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_equal type_name("::_I2"), a.defined_in
            assert_nil a.implemented_in
            assert_nil a.super_method
            assert_method_definition a, ["() -> ::Integer"]
          end
        end
      end
    end
  end

  def test_self_type_interface_methods_overload
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
interface _I1
  def a: () -> void
end

module M0 : _I1
  def a: (Integer) -> String | ...
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M0")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_equal [type_name("::M0"), type_name("::_I1")], a.defs.map(&:defined_in)
            assert_equal [type_name("::M0"), type_name("::M0")], a.defs.map(&:implemented_in)
            assert_equal type_name("::_I1"), a.super_method.defined_in
          end
        end
      end
    end
  end

  def test_mixed_module_methods_building
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Foo
  def foo: () -> void
end

module M0 : Foo
  def bar: () -> void
end

class Bar
  include M0   # Broken include, but RBS cannot detect it.
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M0")).tap do |definition|
          assert_operator definition.methods, :key?, :foo
          assert_operator definition.methods, :key?, :bar
        end

        builder.build_instance(type_name("::Bar")).tap do |definition|
          refute_operator definition.methods, :key?, :foo    # foo is not defined in M0
          assert_operator definition.methods, :key?, :bar
        end
      end
    end
  end

  def test_generic_class_open
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Foo[A]
  def foo: () -> A
end

class Foo[B]
  def bar: () -> B
  attr_reader Bar: B
  @bar: B
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          assert_equal [parse_method_type("() -> A", variables: [:A])],
                       definition.methods[:foo].method_types
          assert_equal [parse_method_type("() -> A", variables: [:A])],
                       definition.methods[:bar].method_types
          assert_equal [parse_method_type("() -> A", variables: [:A])],
                       definition.methods[:Bar].method_types

          assert_equal Types::Variable.build(:A),
                       definition.instance_variables[:@bar].type
          assert_equal Types::Variable.build(:A),
                       definition.instance_variables[:@Bar].type
        end
      end
    end
  end

  def test_generic_class_interface
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Foo[A]
  def foo: () -> A
end

interface _Baz[Y]
  def baz: () -> Y
end

class Foo[C]
  include _Baz[C]
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          assert_equal [parse_method_type("() -> A", variables: [:A])],
                       definition.methods[:foo].method_types
          assert_equal [parse_method_type("() -> A", variables: [:A])],
                       definition.methods[:baz].method_types
        end
      end
    end
  end

  def test_generic_class_module
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class Foo[A]
  def foo: () -> A
end

class Foo[B]
  include Bar[B]
end

module Bar[Y]
  def bar: () -> Y

  @bar: Y
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          assert_equal [parse_method_type("() -> A", variables: [:A])],
                       definition.methods[:foo].method_types
          assert_equal [parse_method_type("() -> A", variables: [:A])],
                       definition.methods[:bar].method_types

          assert_equal Types::Variable.build(:A),
                       definition.instance_variables[:@bar].type
        end
      end
    end
  end

  def test_expand_alias2
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
type opt[T] = T | nil
type pair[S, T] = [S, T]
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_equal(
          parse_type("::Integer | nil"),
          builder.expand_alias2(type_name("::opt"), [parse_type("::Integer")])
        )

        assert_equal(
          parse_type("[::String, bool]"),
          builder.expand_alias2(type_name("::pair"), [parse_type("::String"), parse_type("bool")])
        )

        assert_raises do
          builder.expand_alias2(type_name("::opt"), [])
        end

        assert_raises do
          builder.expand_alias2(type_name("::opt"), [parse_type("bool"), parse_type("top")])
        end
end
    end
  end

  def test_singleton_public_private
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  private
  def self.a: () -> void
end

module M
  private
  def self.b: () -> void
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::C")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_predicate a, :public?
          end
        end

        builder.build_singleton(type_name("::M")).tap do |definition|
          definition.methods[:b].tap do |b|
            assert_predicate b, :public?
          end
        end
      end
    end
  end

  def test_module_function
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  def self?.a: () -> void
end

module M
  def self?.b: () -> void
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::C")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_predicate a, :public?
          end
        end

        builder.build_instance(type_name("::C")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_predicate a, :private?
          end
        end

        builder.build_singleton(type_name("::M")).tap do |definition|
          definition.methods[:b].tap do |b|
            assert_predicate b, :public?
          end
        end

        builder.build_instance(type_name("::M")).tap do |definition|
          definition.methods[:b].tap do |b|
            assert_predicate b, :private?
          end
        end
      end
    end
  end

  def test_alias_visibility
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  def self?.a: () -> void

  public

  alias b a
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::C")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_predicate a, :private?
          end

          definition.methods[:b].tap do |b|
            assert_predicate b, :private?
          end
        end
      end
    end
  end

  def test_alias_visibility_with_special_method
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  def original: () -> void
  alias initialize original

  def self.original: () -> void
  alias self.initialize self.original
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::C")).tap do |definition|
          assert_predicate definition.methods[:original], :public?
          assert_predicate definition.methods[:initialize], :private?
        end

        builder.build_singleton(type_name("::C")).tap do |definition|
          assert_predicate definition.methods[:original], :public?
          assert_predicate definition.methods[:initialize], :public?
        end
      end
    end
  end

  def test_attribute_visibility_with_special_method
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  attr_reader initialize: String
  public attr_reader initialize_copy: String

  attr_reader self.initialize: String
  public attr_reader self.initialize_copy: String
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::C")).tap do |definition|
          assert_predicate definition.methods[:initialize], :private?
          assert_predicate definition.methods[:initialize_copy], :public?
        end

        builder.build_singleton(type_name("::C")).tap do |definition|
          assert_predicate definition.methods[:initialize], :public?
          assert_predicate definition.methods[:initialize_copy], :public?
        end
      end
    end
  end

  def test_def_with_visibility_modifier
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  private def self.a: () -> void
end

module M
  private
  public def b: () -> void
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::C")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_predicate a, :private?
          end
        end

        builder.build_instance(type_name("::M")).tap do |definition|
          definition.methods[:b].tap do |b|
            assert_predicate b, :public?
          end
        end
      end
    end
  end

  def test_attribute_with_visibility_modifier
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  private attr_reader self.a: String
end

module M
  private
  public attr_accessor b: String
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::C")).tap do |definition|
          definition.methods[:a].tap do |a|
            assert_predicate a, :private?
          end
        end

        builder.build_instance(type_name("::M")).tap do |definition|
          definition.methods[:b].tap do |b|
            assert_predicate b, :public?
          end

          definition.methods[:b=].tap do |b|
            assert_predicate b, :public?
          end
        end
      end
    end
  end

  def test_new_alias
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<-EOF)
class C
  def initialize: (String) -> void

  alias self.compile self.new

  alias self.start self.compile
end
      EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::C")).tap do |definition|
          definition.methods[:new].tap do |a|
            assert_equal ["(::String) -> ::C"], a.method_types.map(&:to_s)
          end

          definition.methods[:compile].tap do |a|
            assert_equal ["(::String) -> ::C"], a.method_types.map(&:to_s)
          end

          definition.methods[:start].tap do |a|
            assert_equal ["(::String) -> ::C"], a.method_types.map(&:to_s)
          end
        end
      end
    end
  end

  def test_alias_in_module_from_self_constraints
    loader = RBS::EnvironmentLoader.new
    env = RBS::Environment.from_loader(loader)
      rbs = <<~DEF
module Mod
  alias request send
end

class Foo
  include Mod
end
      DEF
      RBS::Parser.parse_signature(rbs).tap do |buf, dirs, decls|
        env.add_source(RBS::Source::RBS.new(buf, dirs, decls))
      end
      definition_builder = RBS::DefinitionBuilder.new(env: env.resolve_type_names)
      definition_builder.build_instance(RBS::TypeName.parse("::Foo")).tap do |defn|
        defn.methods[:request].tap do |m|
          assert_equal ["(::interned name, *untyped, **untyped) ?{ (?) -> untyped } -> untyped"], m.method_types.map(&:to_s)
        end
      end
      definition_builder.build_instance(RBS::TypeName.parse("::Mod")).tap do |defn|
        defn.methods[:request].tap do |m|
          assert_equal ["(::interned name, *untyped, **untyped) ?{ (?) -> untyped } -> untyped"], m.method_types.map(&:to_s)
        end
      end
  end

  def test_class_definition_inheriting_module
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<~EOF)
        module Mod
        end

        class Foo < Mod
        end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises(RBS::InheritModuleError) { builder.build_instance(type_name("::Foo")) }
        assert_raises(RBS::InheritModuleError) { builder.build_singleton(type_name("::Foo")) }
      end
    end
  end

  def test_prepend_initialize
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<~EOF)
        module M1
        end

        class Foo
          prepend M1

          def initialize: (String) -> void
        end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |instance|
          assert_equal [parse_method_type("(::String) -> void")], instance.methods[:initialize].defs.map(&:type)
        end

        builder.build_singleton(type_name("::Foo")).tap do |singleton|
          assert_equal [parse_method_type("(::String) -> ::Foo")], singleton.methods[:new].defs.map(&:type)
        end
      end
    end
  end

  def test_include_super_overload
    SignatureManager.new do |manager|
      manager.files.merge!(Pathname("foo.rbs") => <<~EOF)
        interface _WithFoo
          def foo: () -> void
        end

        module M1 : _WithFoo
          def foo: (String) -> void
                 | ...
        end

        class Foo1
          def foo: () -> void
                 | (Integer) -> void
        end

        class Foo < Foo1
          include M1
        end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M1")).tap do |definition|
          assert_equal(
            [
              parse_method_type("(::String) -> void"),
              parse_method_type("() -> void"),
            ],
            definition.methods[:foo].defs.map(&:type)
          )
        end

        builder.build_instance(type_name("::Foo")).tap do |definition|
          assert_equal(
            [
              parse_method_type("(::String) -> void"),
              parse_method_type("() -> void"),
              parse_method_type("(::Integer) -> void")
            ],
            definition.methods[:foo].defs.map(&:type)
          )
        end
      end
    end
  end

  def test_build_instance_alias
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~EOF
        class A
        end

        class B = A

        module K = Kernel
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::B")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::A"), definition.type_name
        end

        builder.build_instance(type_name("::K")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::Kernel"), definition.type_name
        end
      end
    end
  end

  def test_build_singleton_alias
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~EOF
        class A
          def initialize: (String) -> void
        end

        class B = A

        module K = Kernel
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::B")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::A"), definition.type_name

          assert_equal [parse_method_type("(::String) -> ::A")], definition.methods[:new].defs.map(&:type)
        end

        builder.build_singleton(type_name("::K")).tap do |definition|
          assert_instance_of Definition, definition
          assert_equal type_name("::Kernel"), definition.type_name
        end
      end
    end
  end

  def test_build_instance_interface_mixin_transitive
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~EOF
        interface _X
          def x: () -> void

          include _Y
        end

        interface _Y
          def y: () -> void

          include _Z
        end

        interface _Z
          def z: () -> void
        end

        class A
          include _X
          extend _X
        end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          assert_instance_of Definition, definition

          assert_operator Set[:x, :y, :z], :<=, Set.new(definition.methods.keys)
        end
      end

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::A")).tap do |definition|
          assert_instance_of Definition, definition

          assert_operator Set[:x, :y, :z], :<=, Set.new(definition.methods.keys)
        end
      end

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_interface(type_name("::_X")).tap do |definition|
          assert_instance_of Definition, definition

          assert_operator Set[:x, :y, :z], :<=, Set.new(definition.methods.keys)
        end
      end
    end
  end

  def test_mixin_method_owners
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~EOF
        class A
          include B
        end

        module B
          def b: () -> void

          attr_reader c: String

          alias d b

          def __id__: () -> void
                    | ...
        end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          assert_instance_of Definition, definition

          definition.methods[:b].tap do |method|
            assert_equal [RBS::TypeName.parse("::B")], method.defs.map(&:defined_in)
            assert_equal [RBS::TypeName.parse("::B")], method.defs.map(&:implemented_in)
          end

          definition.methods[:c].tap do |method|
            assert_equal [RBS::TypeName.parse("::B")], method.defs.map(&:defined_in)
            assert_equal [RBS::TypeName.parse("::B")], method.defs.map(&:implemented_in)
          end

          definition.methods[:d].tap do |method|
            assert_equal [RBS::TypeName.parse("::B")], method.defs.map(&:defined_in)
            assert_equal [RBS::TypeName.parse("::B")], method.defs.map(&:implemented_in)
          end

          definition.methods[:__id__].tap do |method|
            assert_equal [RBS::TypeName.parse("::B"), RBS::TypeName.parse("::Object")], method.defs.map(&:defined_in)
            assert_equal [RBS::TypeName.parse("::B"), RBS::TypeName.parse("::B")], method.defs.map(&:implemented_in)
          end
        end
      end
    end
  end

  def test_extend_overload
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~EOF
        module M
          def f: () -> Integer
        end
        class A
          extend M
          def self.f: () -> String | ...
        end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::A")).tap do |definition|
          assert_instance_of Definition, definition

          definition.methods[:f].tap do |method|
            assert_equal [RBS::TypeName.parse("::A"), RBS::TypeName.parse("::M")], method.defs.map(&:defined_in)
            assert_equal [RBS::TypeName.parse("::A"), RBS::TypeName.parse("::A")], method.defs.map(&:implemented_in)
          end
        end
      end
    end
  end

  def test_module_alias__superclass
    SignatureManager.new do |manager|
      manager.add_file("foo.rbs", <<-EOF)
module Foo
  class Bar
  end
end

module Baz = Foo

class Hoge < Baz::Bar
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Hoge"))
        builder.build_singleton(type_name("::Hoge"))
      end
    end
  end

  def test_module_alias__mixin
    SignatureManager.new do |manager|
      manager.add_file("foo.rbs", <<-EOF)
module Foo
end

module Bar = Foo

class Baz
  include Bar
  include Bar
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Baz"))
        builder.build_singleton(type_name("::Baz"))
      end
    end
  end

  def test_module_alias__module_self
    SignatureManager.new do |manager|
      manager.add_file("foo.rbs", <<-EOF)
class Foo = Integer

module Bar : Foo
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Bar"))
        builder.build_singleton(type_name("::Bar"))
      end
    end
  end

  def test_alias__to_module_self_indirect_method
    SignatureManager.new(system_builtin: false) do |manager|
      manager.add_file("foo.rbs", <<-EOF)
module Kernel
  alias foo __id__
end

module Foo
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo"))
      end
    end
  end

  def test_class_var__mixin__include_defines_class_var
    SignatureManager.new() do |manager|
      manager.add_file("foo.rbs", <<-EOF)
module M1
  @@m1: Integer
end

class Foo
  include M1
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          definition.class_variables[:@@m1].tap do |var|
            assert_instance_of Definition::Variable, var
            assert_equal type_name("::M1"), var.declared_in
            assert_nil var.parent_variable
            assert_equal "@@m1: Integer", var.source.location.source
          end
        end

        builder.build_singleton(type_name("::Foo")).tap do |definition|
          definition.class_variables[:@@m1].tap do |var|
            assert_instance_of Definition::Variable, var
            assert_equal type_name("::M1"), var.declared_in
            assert_nil var.parent_variable
            assert_equal "@@m1: Integer", var.source.location.source
          end
        end
      end
    end
  end

  def test_class_var__mixin__extend_no_class_var
    SignatureManager.new() do |manager|
      manager.add_file("foo.rbs", <<-EOF)
module M1
  @@m1: Integer
end

class Foo
  extend M1
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          assert_nil definition.class_variables[:@@m1]
        end

        builder.build_singleton(type_name("::Foo")).tap do |definition|
          assert_nil definition.class_variables[:@@m1]
        end
      end
    end
  end

  def test_class_var__mixin__prepend_class_var
    SignatureManager.new() do |manager|
      manager.add_file("foo.rbs", <<-EOF)
module M1
  @@m1: Integer
end

class Foo
  prepend M1
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          definition.class_variables[:@@m1].tap do |var|
            assert_instance_of Definition::Variable, var
            assert_equal type_name("::M1"), var.declared_in
            assert_nil var.parent_variable
            assert_equal "@@m1: Integer", var.source.location.source
          end
        end

        builder.build_singleton(type_name("::Foo")).tap do |definition|
          definition.class_variables[:@@m1].tap do |var|
            assert_instance_of Definition::Variable, var
            assert_equal type_name("::M1"), var.declared_in
            assert_nil var.parent_variable
            assert_equal "@@m1: Integer", var.source.location.source
          end
        end
      end
    end
  end

  def test_duplicated_variable
    SignatureManager.new do |manager|
      manager.add_file("instance.rbs", <<-EOF)
class InstanceVariable
  @instance: Integer
  @instance: Integer
end

class AttrInstanceVariable
  attr_accessor instance: Integer
  @instance: Integer
end

class InstanceVariableAttr
  @instance: Integer
  attr_accessor instance: Integer
end

class InstanceVariableAttrInstanceVariable
  @instance: Integer
  attr_accessor instance: Integer
  @instance: Integer
end

class ClassInstanceVariableSingletonAttrClassInstanceVariable
  self.@class_instance: Integer
  attr_accessor self.class_instance: Integer
  self.@class_instance: Integer
end

class ClassInstanceVariable
  self.@class_instance: Integer
  self.@class_instance: Integer
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises(RBS::InstanceVariableDuplicationError) do
          builder.build_instance(type_name("::InstanceVariable"))
        end
        assert_nothing_raised do
          builder.build_instance(type_name("::AttrInstanceVariable"))
        end
        assert_nothing_raised do
          builder.build_instance(type_name("::InstanceVariableAttr"))
        end
        assert_raises(RBS::InstanceVariableDuplicationError) do
          builder.build_instance(type_name("::InstanceVariableAttrInstanceVariable"))
        end
        assert_raises(RBS::ClassInstanceVariableDuplicationError) do
          builder.build_singleton(type_name("::ClassInstanceVariableSingletonAttrClassInstanceVariable"))
        end
        assert_raises(RBS::ClassInstanceVariableDuplicationError) do
          builder.build_singleton(type_name("::ClassInstanceVariable"))
        end
      end
    end
  end

  def test_variable_of_module_included_more_than_once
    SignatureManager.new do |manager|
      manager.add_file("instance.rbs", <<-EOF)
module M
  @m: Integer
end

module N
  include M
end

class IncludedTwice
  include M
  include M
end

class Parent
  include M
end

class IncludedInParent < Parent
  include M
end

class IncludedThroughModule
  include M
  include N
end

module Duplicated
  @m: Integer
  @m: Integer
end

class DuplicatedIncludedTwice
  include Duplicated
  include Duplicated
end

class DuplicatedInClass
  include M
  include M

  @c: Integer
  @c: Integer
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        ["::IncludedTwice", "::IncludedInParent", "::IncludedThroughModule"].each do |name|
          definition = builder.build_instance(type_name(name))
          var = definition.instance_variables[:@m]
          assert_equal parse_type("::Integer"), var.type
          assert_equal type_name("::M"), var.declared_in
        end

        assert_raises(RBS::InstanceVariableDuplicationError) do
          builder.build_instance(type_name("::DuplicatedIncludedTwice"))
        end
        assert_raises(RBS::InstanceVariableDuplicationError) do
          builder.build_instance(type_name("::DuplicatedInClass"))
        end
      end
    end
  end

  def test_annotations__method_def
    SignatureManager.new do |manager|
      manager.add_file("inherited.rbs", <<-EOF)
class A
  %a{method} def foo: %a{overload1} () -> void
                    | %a{overload2} (Integer) -> String
end

class B < A
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method"], method.annotations.map(&:string)
            method.defs[0].tap do |overload|
              assert_equal ["overload1"], overload.overload_annotations.map(&:string)
              assert_equal ["method", "overload1"], overload.each_annotation.map(&:string)
            end
            method.defs[1].tap do |overload|
              assert_equal ["overload2"], overload.overload_annotations.map(&:string)
              assert_equal ["method", "overload2"], overload.each_annotation.map(&:string)
            end
          end
        end

        builder.build_instance(type_name("::B")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method"], method.annotations.map(&:string)
            method.defs[0].tap do |overload|
              assert_equal ["overload1"], overload.overload_annotations.map(&:string)
              assert_equal ["method", "overload1"], overload.each_annotation.map(&:string)
            end
            method.defs[1].tap do |overload|
              assert_equal ["overload2"], overload.overload_annotations.map(&:string)
              assert_equal ["method", "overload2"], overload.each_annotation.map(&:string)
            end
          end
        end
      end
    end
  end

  def test_annotations__method_attribute
    SignatureManager.new do |manager|
      manager.add_file("inherited.rbs", <<-EOF)
class A
  %a{attribute} attr_accessor foo: String
end

class B < A
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["attribute"], method.annotations.map(&:string)
            method.defs[0].tap do |overload|
              assert_equal [], overload.overload_annotations.map(&:string)
              assert_equal ["attribute"], overload.each_annotation.map(&:string)
            end
          end
          definition.methods[:foo=].tap do |method|
            assert_equal ["attribute"], method.annotations.map(&:string)
            method.defs[0].tap do |overload|
              assert_equal [], overload.overload_annotations.map(&:string)
              assert_equal ["attribute"], overload.each_annotation.map(&:string)
            end
          end
        end

        builder.build_instance(type_name("::B")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["attribute"], method.annotations.map(&:string)
            method.defs[0].tap do |overload|
              assert_equal [], overload.overload_annotations.map(&:string)
              assert_equal ["attribute"], overload.each_annotation.map(&:string)
            end
          end
          definition.methods[:foo=].tap do |method|
            assert_equal ["attribute"], method.annotations.map(&:string)
            method.defs[0].tap do |overload|
              assert_equal [], overload.overload_annotations.map(&:string)
              assert_equal ["attribute"], overload.each_annotation.map(&:string)
            end
          end
        end
      end
    end
  end

  def test_annotations__method_def_overloading
    SignatureManager.new do |manager|
      manager.add_file("inherited.rbs", <<-EOF)
class A
  %a{method1} def foo: %a{overload1} () -> void

  %a{method2} def foo: %a{overload2} (Integer) -> void
                     | ...
end

class B < A
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method1", "method2"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload2"], overload.overload_annotations.map(&:string)
              assert_equal ["method1", "method2", "overload2"], overload.each_annotation.map(&:string)
            end
            method.defs[1].tap do |overload|
              assert_equal ["overload1"], overload.overload_annotations.map(&:string)
              assert_equal ["method1", "method2", "overload1"], overload.each_annotation.map(&:string)
            end
          end
        end

        builder.build_instance(type_name("::B")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method1", "method2"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload2"], overload.overload_annotations.map(&:string)
              assert_equal ["method1", "method2", "overload2"], overload.each_annotation.map(&:string)
            end
            method.defs[1].tap do |overload|
              assert_equal ["overload1"], overload.overload_annotations.map(&:string)
              assert_equal ["method1", "method2", "overload1"], overload.each_annotation.map(&:string)
            end
          end
        end
      end
    end
  end

  def test_annotations__method_def_overloading_super
    SignatureManager.new do |manager|
      manager.add_file("inherited.rbs", <<-EOF)
class A
  %a{method1} def foo: %a{overload1} () -> void
end

class B < A
  %a{method2} def foo: %a{overload2} () -> void
                     | ...
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method1"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload1"], overload.overload_annotations.map(&:string)
              assert_equal ["method1", "overload1"], overload.each_annotation.map(&:string)
            end
          end
        end

        builder.build_instance(type_name("::B")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method1", "method2"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload2"], overload.overload_annotations.map(&:string)
              assert_equal ["method1", "method2", "overload2"], overload.each_annotation.map(&:string)
            end
            method.defs[1].tap do |overload|
              assert_equal ["overload1"], overload.overload_annotations.map(&:string)
              assert_equal ["method1", "method2", "overload1"], overload.each_annotation.map(&:string)
            end
          end
        end
      end
    end
  end

  def test_annotations__method_alias
    SignatureManager.new do |manager|
      manager.add_file("inherited.rbs", <<-EOF)
class A
  %a{method} def foo: %a{overload} () -> void

  %a{alias1} alias bar foo
end

class B < A
  %a{alias2} alias baz bar
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload"], overload.overload_annotations.map(&:string)
              assert_equal ["method", "overload"], overload.each_annotation.map(&:string)
            end
          end

          definition.methods[:bar].tap do |method|
            assert_equal ["alias1"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload"], overload.overload_annotations.map(&:string)
              assert_equal ["alias1", "overload"], overload.each_annotation.map(&:string)
            end
          end
        end

        builder.build_instance(type_name("::B")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["method"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload"], overload.overload_annotations.map(&:string)
              assert_equal ["method", "overload"], overload.each_annotation.map(&:string)
            end
          end

          definition.methods[:bar].tap do |method|
            assert_equal ["alias1"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload"], overload.overload_annotations.map(&:string)
              assert_equal ["alias1", "overload"], overload.each_annotation.map(&:string)
            end
          end

          definition.methods[:baz].tap do |method|
            assert_equal ["alias2"], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload"], overload.overload_annotations.map(&:string)
              assert_equal ["alias2", "overload"], overload.each_annotation.map(&:string)
            end
          end
        end
      end
    end
  end

  def test_annotations__new_method
    SignatureManager.new do |manager|
      manager.add_file("inherited.rbs", <<-EOF)
class A
  %a{method} def initialize: %a{overload} () -> void
end
      EOF

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_singleton(type_name("::A")).tap do |definition|
          definition.methods[:new].tap do |method|
            assert_equal [], method.annotations.map(&:string)

            method.defs[0].tap do |overload|
              assert_equal ["overload"], overload.overload_annotations.map(&:string)
              assert_equal ["overload"], overload.each_annotation.map(&:string)
            end
          end
        end
      end
    end
  end

  def test_inline_decl__class
    SignatureManager.new do |manager|
      manager.add_ruby_file("inherited.rbs", <<~RUBY)
        class A
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:__id__].tap do |method|
            assert_equal type_name("::Object"), method.defined_in
          end
        end

        builder.build_singleton(type_name("::A")).tap do |definition|
          definition.methods[:new].tap do |method|
            assert_equal type_name("::BasicObject"), method.defined_in
          end
        end
      end
    end
  end

  def test_inline_decl__module
    SignatureManager.new do |manager|
      manager.add_ruby_file("inherited.rbs", <<~RUBY)
        module A
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:__id__].tap do |method|
            assert_equal type_name("::Object"), method.defined_in
          end
        end

        builder.build_singleton(type_name("::A")).tap do |definition|
          definition.methods[:__id__].tap do |method|
            assert_equal type_name("::Object"), method.defined_in
          end
        end
      end
    end
  end

  def test_inline_decl__class_def__untyped
    SignatureManager.new do |manager|
      manager.add_ruby_file("inherited.rbs", <<~RUBY)
        class A
          def hello(x) = 123
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:hello].tap do |method|
            assert_equal type_name("::A"), method.defined_in
            assert_equal type_name("::A"), method.implemented_in

            assert_equal [parse_method_type("(?) -> untyped")], method.method_types
            assert_equal [parse_method_type("(?) -> untyped")], method.defs.map(&:type)

            assert_equal [], method.annotations
          end
        end
      end
    end
  end

  def test_inline_decl__class_def__typed
    SignatureManager.new do |manager|
      manager.add_ruby_file("inherited.rbs", <<~RUBY)
        class A
          # @rbs (String) -> Integer
          def hello(x) = 123
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          definition.methods[:hello].tap do |method|
            assert_equal type_name("::A"), method.defined_in
            assert_equal type_name("::A"), method.implemented_in

            assert_equal [parse_method_type("(::String) -> ::Integer")], method.method_types
            assert_equal [parse_method_type("(::String) -> ::Integer")], method.defs.map(&:type)

            assert_equal [], method.annotations
          end
        end
      end
    end
  end

  def test_inline_decl__class_with_super
    SignatureManager.new do |manager|
      manager.add_ruby_file(Pathname("a.rb"), <<~RUBY)
        class Parent
          # @rbs () -> String
          def parent_method = ""
        end

        class Child < Parent
          def child_method
            "child"
          end
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Child")).tap do |definition|
          # Should have methods from both Child and Parent
          assert_equal Set[:child_method, :parent_method], Set.new(definition.methods.keys) & Set[:child_method, :parent_method]

          definition.methods[:parent_method].tap do |method|
            assert_equal type_name("::Parent"), method.defined_in
            assert_equal type_name("::Parent"), method.implemented_in
            assert_equal [parse_method_type("() -> ::String")], method.method_types
          end

          definition.methods[:child_method].tap do |method|
            assert_equal type_name("::Child"), method.defined_in
            assert_equal type_name("::Child"), method.implemented_in
            assert_equal [parse_method_type("(?) -> untyped")], method.method_types
          end
        end

        # Check ancestors
        ancestors = builder.ancestor_builder.instance_ancestors(type_name("::Child"))
        assert_equal type_name("::Parent"), ancestors.ancestors[1].name
      end
    end
  end

  def test_inline_decl__class_with_super_type_args
    SignatureManager.new do |manager|
      manager.files[Pathname("generics.rbs")] = <<~RBS
        class MyArray[T]
          def first: () -> T
        end
      RBS

      manager.add_ruby_file("string_array.rb", <<~RUBY)
        class StringArray < MyArray #[String]
          def last
            "last"
          end
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::StringArray")).tap do |definition|
          # Should have methods from both StringArray and MyArray
          assert_equal Set[:last, :first], Set.new(definition.methods.keys) & Set[:last, :first]

          definition.methods[:first].tap do |method|
            assert_equal type_name("::MyArray"), method.defined_in
            assert_equal type_name("::MyArray"), method.implemented_in
            # Type should be substituted with String
            assert_equal [parse_method_type("() -> ::String")], method.method_types
          end

          definition.methods[:last].tap do |method|
            assert_equal type_name("::StringArray"), method.defined_in
            assert_equal type_name("::StringArray"), method.implemented_in
            assert_equal [parse_method_type("(?) -> untyped")], method.method_types
          end
        end
      end
    end
  end

  def test_ruby_mixin_members
    SignatureManager.new do |manager|
      manager.files[Pathname("modules.rbs")] = <<EOF
module M1[T]
  def m1_method: [U] () { (T) -> U } -> Hash[T, U]
end

module M2
  def m2_method: (untyped) -> bool
end

module M3
  def m3_method: () -> String
end
EOF

      manager.add_ruby_file("mixin_test.rb", <<~RUBY)
        class A
          include M1 #[String]
          extend M2
          prepend M3
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::A")).tap do |definition|
          # Test include: should have m1_method from M1[String]
          definition.methods[:m1_method].tap do |method|
            assert_equal type_name("::M1"), method.defined_in
            assert_equal type_name("::M1"), method.implemented_in
            assert_equal [parse_method_type("[U] () { (::String) -> U } -> ::Hash[::String, U]")], method.method_types
          end

          # Test prepend: should have m3_method from M3
          definition.methods[:m3_method].tap do |method|
            assert_equal type_name("::M3"), method.defined_in
            assert_equal type_name("::M3"), method.implemented_in
            assert_equal [parse_method_type("() -> ::String")], method.method_types
          end
        end

        builder.build_singleton(type_name("::A")).tap do |definition|
          # Test extend: should have m2_method from M2
          definition.methods[:m2_method].tap do |method|
            assert_equal type_name("::M2"), method.defined_in
            assert_equal type_name("::M2"), method.implemented_in
            assert_equal [parse_method_type("(untyped) -> bool")], method.method_types
          end
        end
      end
    end
  end

  def test_ruby_attribute_members_untyped
    SignatureManager.new do |manager|
      manager.add_ruby_file("attributes.rb", <<~RUBY)
        class AttributeTest
          attr_reader :name
          attr_writer :age
          attr_accessor :email
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::AttributeTest")).tap do |definition|
          # Test attr_reader generates reader method
          assert_method_definition definition.methods[:name], ["() -> untyped"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@name], "untyped"

          # Test attr_writer generates writer method
          assert_method_definition definition.methods[:age=], ["(untyped age) -> untyped"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@age], "untyped"

          # Test attr_accessor generates both reader and writer methods
          assert_method_definition definition.methods[:email], ["() -> untyped"], accessibility: :public
          assert_method_definition definition.methods[:email=], ["(untyped email) -> untyped"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@email], "untyped"
        end
      end
    end
  end

  def test_ruby_attribute_members_typed
    SignatureManager.new do |manager|
      manager.add_ruby_file("typed_attributes.rb", <<~RUBY)
        class TypedAttributeTest
          attr_reader :name #: String

          attr_writer :age #: Integer

          attr_accessor :email #: String
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::TypedAttributeTest")).tap do |definition|
          # Test typed attr_reader
          assert_method_definition definition.methods[:name], ["() -> ::String"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@name], "::String"

          # Test typed attr_writer
          assert_method_definition definition.methods[:age=], ["(::Integer age) -> ::Integer"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@age], "::Integer"

          # Test typed attr_accessor
          assert_method_definition definition.methods[:email], ["() -> ::String"], accessibility: :public
          assert_method_definition definition.methods[:email=], ["(::String email) -> ::String"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@email], "::String"
        end
      end
    end
  end

  def test_ruby_attribute_members_multiple_names
    SignatureManager.new do |manager|
      manager.add_ruby_file("multiple_attributes.rb", <<~RUBY)
        class MultipleAttributeTest
          attr_reader :first_name, :last_name #: String

          attr_accessor :x, :y #: Integer
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::MultipleAttributeTest")).tap do |definition|
          # Test multiple attr_reader names
          assert_method_definition definition.methods[:first_name], ["() -> ::String"], accessibility: :public
          assert_method_definition definition.methods[:last_name], ["() -> ::String"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@first_name], "::String"
          assert_ivar_definition definition.instance_variables[:@last_name], "::String"

          # Test multiple attr_accessor names
          assert_method_definition definition.methods[:x], ["() -> ::Integer"], accessibility: :public
          assert_method_definition definition.methods[:x=], ["(::Integer x) -> ::Integer"], accessibility: :public
          assert_method_definition definition.methods[:y], ["() -> ::Integer"], accessibility: :public
          assert_method_definition definition.methods[:y=], ["(::Integer y) -> ::Integer"], accessibility: :public
          assert_ivar_definition definition.instance_variables[:@x], "::Integer"
          assert_ivar_definition definition.instance_variables[:@y], "::Integer"
        end
      end
    end
  end

  def test_ruby_attribute_members_docs
    SignatureManager.new do |manager|
      manager.add_ruby_file("a.rb", <<~RUBY)
        class MultipleAttributeTest
          # This is a document for attribute
          #
          # @rbs () -> String
          attr_reader :test #: String

          # Line 1
          #
          # Line 2
          # @rbs () -> String -- this is ignored
          #
          # Line 3
          attr_reader :test2 #: untyped
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::MultipleAttributeTest")).tap do |definition|
          definition.methods[:test].tap do |method|
            assert_equal ["This is a document for attribute\n"], method.comments.map(&:string)
          end

          definition.methods[:test2].tap do |method|
            assert_equal ["Line 1\n\nLine 2\n\nLine 3"], method.comments.map(&:string)
          end
        end
      end
    end
  end

  def test_ruby_def_members_docs
    SignatureManager.new do |manager|
      manager.add_ruby_file("a.rb", <<~RUBY)
        class MultipleAttributeTest
          # This is a document for foo method
          #
          # @rbs return: String?
          def foo = nil

          # Line 1
          #
          # Line 2
          # @rbs () -> Integer
          #
          # Line 3
          def bar = 123

          # @rbs return: untyped
          def baz = nil
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::MultipleAttributeTest")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["This is a document for foo method\n"], method.comments.map(&:string)
          end

          definition.methods[:bar].tap do |method|
            assert_equal ["Line 1\n\nLine 2\n\nLine 3"], method.comments.map(&:string)
          end

          definition.methods[:baz].tap do |method|
            assert_equal [], method.comments
          end
        end
      end
    end
  end

  def test_inline_instance_variable_declarations
    SignatureManager.new do |manager|
      manager.add_ruby_file("person.rb", <<~RUBY)
        class Person
          # @rbs @name: String
          # @rbs @age: Integer?

          def initialize(name, age)
            @name = name
            @age = age
          end
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Person")).tap do |definition|
          assert_instance_of Definition, definition

          # Verify instance variables are present
          assert_equal [:@name, :@age].sort, definition.instance_variables.keys.sort

          # Check @name type
          definition.instance_variables[:@name].tap do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::String"), variable.type
            assert_equal type_name("::Person"), variable.declared_in
          end

          # Check @age type
          definition.instance_variables[:@age].tap do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::Integer?"), variable.type
            assert_equal type_name("::Person"), variable.declared_in
          end
        end
      end
    end
  end

  def test_inline_instance_variable_with_complex_types
    SignatureManager.new do |manager|
      manager.add_ruby_file("container.rb", <<~RUBY)
        class Container
          # @rbs @items: Array[String]
          # @rbs @metadata: Integer

          def initialize
            @items = ""
            @metadata = 42
          end
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Container")).tap do |definition|
          assert_instance_of Definition, definition

          # Verify instance variables are present
          assert_equal [:@items, :@metadata].sort, definition.instance_variables.keys.sort

          # Check @items type
          definition.instance_variables[:@items].tap do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal "Array[::String]", variable.type.to_s
            assert_equal type_name("::Container"), variable.declared_in
          end

          # Check @metadata type
          definition.instance_variables[:@metadata].tap do |variable|
            assert_instance_of Definition::Variable, variable
            assert_equal parse_type("::Integer"), variable.type
            assert_equal type_name("::Container"), variable.declared_in
          end
        end
      end
    end
  end

  def test_inline_instance_variable_declarations_duplicates
    SignatureManager.new do |manager|
      manager.add_ruby_file("person.rb", <<~RUBY)
        class Person
          # @rbs @name: String
          # @rbs @name: Integer

          def initialize(name, age)
            @name = name
            @age = age
          end
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        assert_raises RBS::InstanceVariableDuplicationError do
          builder.build_instance(type_name("::Person"))
        end
      end
    end
  end

  def test_inline_method_types__overloading
    SignatureManager.new do |manager|
      manager.files[Pathname("base.rbs")] = <<~RBS
        class Base
          def foo: () -> String
          def bar: () -> String
        end
      RBS

      manager.add_ruby_file("child.rb", <<~RUBY)
        class Child < Base
          # @rbs (Integer) -> String | ...
          def foo(x = nil) = ""

          # @rbs ...
          def bar = ""
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Child")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["(::Integer) -> ::String", "() -> ::String"], method.method_types.map(&:to_s)
            assert_equal type_name("::Child"), method.defs[0].defined_in
            assert_equal type_name("::Base"), method.defs[1].defined_in
          end

          definition.methods[:bar].tap do |method|
            assert_equal ["() -> ::String"], method.method_types.map(&:to_s)
            assert_equal type_name("::Base"), method.defs[0].defined_in
          end
        end
      end
    end
  end

  def test_inline_method_unannotated_overriding
    SignatureManager.new do |manager|
      manager.files[Pathname("base.rbs")] = <<~RBS
        class Base
          def foo: () -> String
        end
      RBS

      manager.add_ruby_file("child.rb", <<~RUBY)
        class Child < Base
          def foo = ""
        end

        class Orphan
          def bar = ""
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        # Unannotated method with parent definition → behaves like @rbs ...
        builder.build_instance(type_name("::Child")).tap do |definition|
          definition.methods[:foo].tap do |method|
            assert_equal ["() -> ::String"], method.method_types.map(&:to_s)
            assert_equal type_name("::Base"), method.defs[0].defined_in
          end
        end

        # Unannotated method without parent definition → (?) -> untyped
        builder.build_instance(type_name("::Orphan")).tap do |definition|
          definition.methods[:bar].tap do |method|
            assert_equal ["(?) -> untyped"], method.method_types.map(&:to_s)
          end
        end
      end
    end
  end

  def test_inline_decl__module_self
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        interface _StringConvertible
          def to_str: () -> String
        end
      RBS

      manager.add_ruby_file("a.rb", <<~RUBY)
        # @rbs module-self: _StringConvertible
        module M
          # @rbs () -> String
          def display
            to_str
          end
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M")).tap do |definition|
          assert_equal Set[:to_str, :display], Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:to_str], ["() -> ::String"], accessibility: :public
          assert_method_definition definition.methods[:display], ["() -> ::String"], accessibility: :public
        end
      end
    end
  end

  def test_inline_decl__module_self_multiple
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        interface _Each[T]
          def each: () { (T) -> void } -> void
        end

        interface _Size
          def size: () -> Integer
        end
      RBS

      manager.add_ruby_file("a.rb", <<~RUBY)
        # @rbs module-self: _Each[String]
        # @rbs module-self: _Size
        module M
        end
      RUBY

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M")).tap do |definition|
          assert_equal Set[:each, :size], Set.new(definition.methods.keys)
          assert_method_definition definition.methods[:each], ["() { (::String) -> void } -> void"], accessibility: :public
          assert_method_definition definition.methods[:size], ["() -> ::Integer"], accessibility: :public
        end
      end
    end
  end

  def test_build_instance_module_singleton_self_types
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Model
  def self.find: (Integer) -> instance
  def self.table: () -> String
  self.@count: Integer
  def save: () -> bool
end

module ClassMethods : singleton(Model)
  def find_or_raise: (Integer) -> Model
  def table: () -> Symbol
end

class User < Model
  extend ClassMethods
end

class Other
  include ClassMethods
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::ClassMethods")).tap do |definition|
          # Singleton methods of Model are available, where `instance` is the instance type of Model
          assert_method_definition definition.methods[:find], ["(::Integer) -> ::Model"], accessibility: :public
          assert_equal type_name("::Model"), definition.methods[:find].defined_in

          # Methods defined in the module win
          assert_method_definition definition.methods[:table], ["() -> ::Symbol"], accessibility: :public
          assert_equal type_name("::ClassMethods"), definition.methods[:table].defined_in

          assert_method_definition definition.methods[:find_or_raise], ["(::Integer) -> ::Model"], accessibility: :public

          # Instance methods of Model are not available
          assert_nil definition.methods[:save]

          # Class instance variables of Model are available
          assert_equal parse_type("::Integer"), definition.instance_variables[:@count].type
        end

        builder.build_singleton(type_name("::User")).tap do |definition|
          assert_method_definition definition.methods[:find_or_raise], ["(::Integer) -> ::Model"], accessibility: :public
          assert_method_definition definition.methods[:find], ["(::Integer) -> instance"], accessibility: :public
        end

        builder.build_instance(type_name("::Other")).tap do |definition|
          assert_method_definition definition.methods[:find_or_raise], ["(::Integer) -> ::Model"], accessibility: :public
          assert_nil definition.methods[:find]
        end
      end
    end
  end

  def test_build_instance_module_multiple_singleton_self_types
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class A
  def self.a: () -> Integer
  def self.shared: () -> Integer
end

class B
  def self.b: () -> String
  def self.shared: () -> String
end

interface _Each
  def each: () -> void
end

module M : singleton(A), singleton(B), _Each
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::M")).tap do |definition|
          assert_method_definition definition.methods[:a], ["() -> ::Integer"], accessibility: :public
          assert_method_definition definition.methods[:b], ["() -> ::String"], accessibility: :public
          assert_method_definition definition.methods[:each], ["() -> void"], accessibility: :public

          # The later self type has the precedence
          assert_method_definition definition.methods[:shared], ["() -> ::String"], accessibility: :public
        end
      end
    end
  end

  def test_build_instance_module_singleton_self_types_instance
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module Finder
  def find_by_name: (String) -> instance
end

class Box[T]
  extend Finder

  def self.make: () -> instance
  def self.klass: () -> class
  self.@cache: Hash[Symbol, instance]
end

module BoxMethods : singleton(Box)
  alias make2 make
end

class A
  def self.a: () -> instance
end

class B
  def self.b: () -> instance
end

module M : singleton(A), singleton(B)
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::BoxMethods")).tap do |definition|
          # `instance` is the instance type of the class, with `untyped` type arguments
          assert_method_definition definition.methods[:make], ["() -> ::Box[untyped]"], accessibility: :public
          # `class` is the singleton type of the class
          assert_method_definition definition.methods[:klass], ["() -> singleton(::Box)"], accessibility: :public
          assert_method_definition definition.methods[:make2], ["() -> ::Box[untyped]"], accessibility: :public
          assert_equal parse_type("::Hash[::Symbol, ::Box[untyped]]"), definition.instance_variables[:@cache].type

          # The methods of the modules that the class extends, too
          assert_method_definition definition.methods[:find_by_name], ["(::String) -> ::Box[untyped]"], accessibility: :public
        end

        builder.build_instance(type_name("::M")).tap do |definition|
          assert_method_definition definition.methods[:a], ["() -> ::A"], accessibility: :public
          assert_method_definition definition.methods[:b], ["() -> ::B"], accessibility: :public
        end

        builder.build_singleton(type_name("::Box")).tap do |definition|
          # The singleton class itself has `instance` and `class` as written
          assert_method_definition definition.methods[:make], ["() -> instance"], accessibility: :public
          assert_method_definition definition.methods[:klass], ["() -> class"], accessibility: :public
          assert_method_definition definition.methods[:find_by_name], ["(::String) -> instance"], accessibility: :public
        end
      end
    end
  end

  def test_build_instance_module_instance_self_types_instance
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module Copier
  def copy_with: () -> instance
end

class Copyable
  include Copier

  def copy: () -> instance
  def klass: () -> class
  @items: Hash[Symbol, instance]
end

module CopyHelper : Copyable
  alias copy2 copy
end

module Container[T]
  def dup3: () -> instance
  def get: () -> T
end

class IntContainer
  include Container[Integer]
end

module ContainerHelper : Container[Integer]
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::CopyHelper")).tap do |definition|
          # `instance` and `class` are the instance type and the singleton type of the class
          assert_method_definition definition.methods[:copy], ["() -> ::Copyable"], accessibility: :public
          assert_method_definition definition.methods[:klass], ["() -> singleton(::Copyable)"], accessibility: :public
          assert_method_definition definition.methods[:copy2], ["() -> ::Copyable"], accessibility: :public
          assert_equal parse_type("::Hash[::Symbol, ::Copyable]"), definition.instance_variables[:@items].type

          # The methods of the modules that the class includes, too
          assert_method_definition definition.methods[:copy_with], ["() -> ::Copyable"], accessibility: :public
        end

        builder.build_instance(type_name("::Copyable")).tap do |definition|
          assert_method_definition definition.methods[:copy], ["() -> instance"], accessibility: :public
          assert_method_definition definition.methods[:copy_with], ["() -> instance"], accessibility: :public
        end

        # The layers of `Container[Integer]` are not shared by the two
        builder.build_instance(type_name("::IntContainer")).tap do |definition|
          assert_method_definition definition.methods[:dup3], ["() -> instance"], accessibility: :public
          assert_method_definition definition.methods[:get], ["() -> ::Integer"], accessibility: :public
        end

        builder.build_instance(type_name("::ContainerHelper")).tap do |definition|
          assert_method_definition definition.methods[:dup3], ["() -> ::Container[untyped]"], accessibility: :public
          assert_method_definition definition.methods[:get], ["() -> ::Integer"], accessibility: :public
        end
      end
    end
  end

  def test_method_table
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        class Foo
          def foo: () -> String

          alias bar foo

          private

          def baz: () -> Integer
        end
      RBS

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          methods = definition.methods
          assert_instance_of Definition::MethodTable, methods

          assert_operator methods, :key?, :foo
          assert_operator methods, :key?, :__id__
          refute_operator methods, :key?, :no_such_method

          assert_method_definition methods[:foo], ["() -> ::String"], accessibility: :public
          assert_same methods[:foo], methods[:foo]
          assert_same methods[:foo], methods.fetch(:foo)
          assert_nil methods[:no_such_method]

          assert_raises(KeyError) { methods.fetch(:no_such_method) }
          assert_equal :default, methods.fetch(:no_such_method, :default)
          assert_equal :no_such_method, methods.fetch(:no_such_method) {|name| name }

          # The methods of the ancestors come first
          object_methods = builder.build_instance(type_name("::Object")).methods.keys
          assert_equal object_methods + [:foo, :bar, :baz], methods.keys
          assert_equal methods.keys, methods.each_key.to_a
          assert_equal methods.keys, methods.each.map {|name, _| name }
          assert_equal methods.keys.size, methods.size
          refute_predicate methods, :empty?

          assert_equal methods.keys.map {|name| methods[name] }, methods.values
          assert_equal methods.values, methods.each_value.to_a

          pairs = [] #: Array[[Symbol, RBS::Definition::Method]]
          methods.each {|pair| pairs << pair }
          assert_equal methods.keys.zip(methods.values), pairs

          hash = methods.to_h
          assert_instance_of Hash, hash
          assert_equal methods.keys, hash.keys
          assert_same methods[:bar], hash[:bar]

          assert_equal [:baz, :initialize, :puts, :respond_to_missing?], methods.select {|_, method| method.private? }.keys.sort
          assert_equal methods.size - 4, methods.reject {|_, method| method.private? }.size
          assert_equal methods.size - 4, methods.count {|_, method| method.public? }
          assert_equal hash.transform_values(&:accessibility), methods.transform_values(&:accessibility)

          assert_equal hash, methods
          assert_equal methods, builder.build_instance(type_name("::Foo")).methods
        end
      end
    end
  end

  def test_method_table_shares_methods
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        module M
          def m: () -> String

          def to_i: () -> Integer
        end

        module G[T]
          def g: () -> T

          def h: () -> Integer
        end

        class Foo
          include M
          include G[String]
        end

        class Bar < Foo
          include G[String]
        end

        class Baz
          include M
          include G[Integer]

          def to_i: () -> Integer
        end

        class Qux[T]
          def qux: () -> T
        end

        class Quux < Qux[String]
        end
      RBS

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        object = builder.build_instance(type_name("::Object"))
        m = builder.build_instance(type_name("::M"))
        foo = builder.build_instance(type_name("::Foo"))
        bar = builder.build_instance(type_name("::Bar"))
        baz = builder.build_instance(type_name("::Baz"))

        # The methods of the super class are the methods of the class
        assert_same object.methods[:__id__], foo.methods[:__id__]
        assert_same foo.methods[:m], bar.methods[:m]

        # The methods of a module are shared by the classes that have the same method to override
        assert_same foo.methods[:m], baz.methods[:m]
        assert_same foo.methods[:to_i], baz.methods[:to_i].super_method
        assert_same object.methods[:to_i], foo.methods[:to_i].super_method

        # A module doesn't have the methods of `BasicObject`, but shares the methods of `Object` with the other modules
        refute_same object.methods[:__id__], m.methods[:__id__]
        assert_nil m.methods[:__id__].super_method
        assert_same m.methods[:__id__], builder.build_instance(type_name("::G")).methods[:__id__]

        # The methods of a generic module are shared when the type arguments are the same
        assert_same foo.methods[:g], bar.methods[:g].super_method
        refute_same foo.methods[:g], bar.methods[:g]
        refute_same foo.methods[:g], baz.methods[:g]
        assert_method_definition baz.methods[:g], ["() -> ::Integer"]

        # The methods of a generic super class are shared unless the type arguments are substituted
        qux = builder.build_instance(type_name("::Qux"))
        quux = builder.build_instance(type_name("::Quux"))
        assert_same object.methods[:__id__], quux.methods[:__id__]
        refute_same qux.methods[:qux], quux.methods[:qux]
        assert_method_definition quux.methods[:qux], ["() -> ::String"]
      end
    end
  end

  def test_method_table_resolves_methods_on_demand
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        class Foo
          def foo: () -> String

          def bar: () -> Integer
        end
      RBS

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        definition = builder.build_instance(type_name("::Foo"))
        resolved = definition.methods.instance_variable_get(:@methods)

        assert_empty resolved

        assert_operator definition.methods, :key?, :foo
        definition.methods.each_key {}
        definition.methods.size
        assert_empty resolved

        foo = definition.methods[:foo]
        assert_equal [:foo], resolved.keys

        # All of the methods are resolved into another hash, which has the methods resolved before
        definition.methods.each {}
        assert_equal [:foo], resolved.keys
        assert_equal definition.methods.keys.sort, definition.methods.resolved_methods.keys.sort
        assert_same definition.methods.resolved_methods, definition.methods.resolved_methods
        assert_same foo, definition.methods[:foo]
        assert_same foo, definition.methods.resolved_methods[:foo]

        # The methods converted before are kept, too
        mapped = definition.map_method_type {|method_type| method_type.update(location: nil) }
        bar = mapped.methods[:bar]
        refute_same definition.methods[:bar], bar
        mapped.methods.each {}
        assert_same bar, mapped.methods[:bar]
        assert_equal definition.methods.keys.sort, mapped.methods.resolved_methods.keys.sort
      end
    end
  end

  def test_build_instance_mixin_alias_error
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        interface _Hello
          def hello: () -> void
        end

        module M : _Hello
          alias hi hello
        end

        module N
          alias hi hello
        end

        class Foo
          include M
        end

        class Bar
          include N

          def hello: () -> void
        end

        class Baz
          def hello: () -> void

          include N
        end
      RBS

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        # The alias is resolved with the self type of the module
        assert_method_definition builder.build_instance(type_name("::M")).methods[:hi], ["() -> void"]
        assert_method_definition builder.build_instance(type_name("::Foo")).methods[:hi], ["() -> void"]

        # The errors are detected when the definitions are built, without resolving the methods
        assert_raises(UnknownMethodAliasError) { builder.build_instance(type_name("::N")) }
        assert_raises(UnknownMethodAliasError) { builder.build_instance(type_name("::Bar")) }
        assert_raises(UnknownMethodAliasError) { builder.build_instance(type_name("::Baz")) }
      end
    end
  end

  def test_update
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        module M
          def m: () -> String
        end

        class Foo
          include M

          def foo: () -> String
        end

        class Bar < Foo
        end

        class Baz
          include M
        end
      RBS

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        foo = builder.build_instance(type_name("::Foo"))
        bar = builder.build_instance(type_name("::Bar"))
        baz = builder.build_instance(type_name("::Baz"))
        baz_m = baz.methods[:m]

        buffer = RBS::Buffer.new(name: Pathname("foo2.rbs"), content: <<~RBS)
          class Foo
            def foo: () -> Integer
                   | ...

            def foo2: () -> Symbol
          end
        RBS
        _, dirs, decls = RBS::Parser.parse_signature(buffer)

        new_env = env.unload(Set[])
        new_env.add_source(RBS::Source::RBS.new(buffer, dirs, decls))
        new_env = new_env.resolve_type_names

        new_builder = builder.update(
          env: new_env,
          ancestor_builder: DefinitionBuilder::AncestorBuilder.new(env: new_env),
          except: [type_name("::Foo"), type_name("::Bar")]
        )

        # The definitions of the other types are kept
        assert_same baz, new_builder.build_instance(type_name("::Baz"))
        assert_same baz_m, new_builder.build_instance(type_name("::Baz")).methods[:m]

        new_builder.build_instance(type_name("::Foo")).tap do |definition|
          refute_same foo, definition
          assert_method_definition definition.methods[:foo], ["() -> ::Integer", "() -> ::String"]
          assert_method_definition definition.methods[:foo2], ["() -> ::Symbol"]
          assert_method_definition definition.methods[:m], ["() -> ::String"]
        end

        new_builder.build_instance(type_name("::Bar")).tap do |definition|
          refute_same bar, definition
          assert_method_definition definition.methods[:foo2], ["() -> ::Symbol"]
        end

        # The definitions of the builder that is updated are not changed
        assert_same foo, builder.build_instance(type_name("::Foo"))
        refute_operator foo.methods, :key?, :foo2
        assert_method_definition bar.methods[:foo], ["() -> ::String"]
      end
    end
  end

  def test_type_def_substitutes_type_on_demand
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        module M[T]
          def m: () -> T

          def n: () -> Integer
               | [T] (T) -> T

          alias m2 m
        end

        class Foo
          include M[String]

          def foo: () -> String
        end
      RBS

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          m = definition.methods[:m].defs[0]
          foo = definition.methods[:foo].defs[0]

          # The type arguments of the module are substituted when the type is requested
          assert_nil m.instance_variable_get(:@type)
          assert_instance_of RBS::MethodType, foo.instance_variable_get(:@type)

          assert_equal parse_method_type("() -> ::String"), m.type
          assert_same m.type, m.instance_variable_get(:@type)
          assert_same m.type, m.type

          assert_equal ["() -> ::Integer", "[T] (T) -> T"], definition.methods[:n].method_types.map(&:to_s)
          assert_equal parse_method_type("() -> ::String"), foo.type

          # An alias has the type of the original method
          assert_same m.type, definition.methods[:m2].defs[0].type
        end

        builder.build_instance(type_name("::Foo")).tap do |definition|
          # A type def given a substitution works like one with the substituted type
          m2 = definition.methods[:m2]
          original = builder.build_instance(type_name("::M")).methods[:m].defs[0]
          type_def = Definition::Method::TypeDef.new(
            type: original.type,
            subst: RBS::Substitution.build([:T], [parse_type("::String")]),
            member: original.member,
            defined_in: original.defined_in,
            implemented_in: original.implemented_in
          )

          assert_equal m2.alias_of.defs[0], type_def
          assert_equal parse_method_type("() -> ::String"), type_def.update(implemented_in: nil).type
        end
      end
    end
  end

  def test_annotations_are_allocated_on_demand
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<~RBS
        class Foo
          def foo: () -> String

          %a{deprecated}
          def bar: %a{pure} () -> String
                 | () { () -> void } -> String
        end
      RBS

      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        builder.build_instance(type_name("::Foo")).tap do |definition|
          foo = definition.methods[:foo]
          bar = definition.methods[:bar]

          # A method without annotations has no array of annotations until it is requested
          assert_nil foo.instance_variable_get(:@annotations)
          assert_nil foo.defs[0].instance_variable_get(:@member_annotations)
          assert_nil foo.defs[0].instance_variable_get(:@overload_annotations)

          assert_empty foo.defs[0].each_annotation.to_a
          assert_nil foo.defs[0].update(implemented_in: nil).instance_variable_get(:@member_annotations)
          assert_nil foo.update(accessibility: :private).instance_variable_get(:@annotations)
          assert_nil foo.defs[0].instance_variable_get(:@member_annotations)
          assert_nil foo.instance_variable_get(:@annotations)

          assert_equal [], foo.annotations
          assert_equal [], foo.extra_annotations
          assert_equal [], foo.defs[0].member_annotations
          assert_equal [], foo.defs[0].overload_annotations
          assert_equal [], foo.defs[0].annotations

          # The arrays can be updated
          foo.defs[0].member_annotations << AST::Annotation.new(string: "hello", location: nil)
          assert_equal ["hello"], foo.defs[0].each_annotation.map(&:string)
          assert_equal ["hello"], foo.defs[0].update(implemented_in: nil).member_annotations.map(&:string)

          assert_equal ["deprecated"], bar.annotations.map(&:string)
          assert_equal ["deprecated"], bar.update(accessibility: :private).annotations.map(&:string)
          assert_equal [], bar.update(annotations: []).annotations

          assert_equal ["deprecated"], bar.defs[0].member_annotations.map(&:string)
          assert_equal ["pure"], bar.defs[0].overload_annotations.map(&:string)
          assert_equal ["deprecated", "pure"], bar.defs[0].each_annotation.map(&:string)
          assert_equal ["deprecated"], bar.defs[1].each_annotation.map(&:string)
          assert_equal ["deprecated", "pure"], bar.defs[0].update(implemented_in: nil).each_annotation.map(&:string)

          # The writers store copies of the arrays
          annotations = [AST::Annotation.new(string: "world", location: nil)]
          bar.annotations = annotations
          bar.defs[1].member_annotations = annotations
          bar.defs[1].overload_annotations = annotations
          annotations.clear

          assert_equal ["world"], bar.annotations.map(&:string)
          assert_equal ["world", "world"], bar.defs[1].each_annotation.map(&:string)

          bar.annotations = []
          assert_equal [], bar.annotations
        end
      end
    end
  end
end
