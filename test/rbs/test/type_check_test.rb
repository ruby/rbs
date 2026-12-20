require "test_helper"

require "rbs/test"
require "logger"

RSPEC_MOCK = -> { double('foo') }

class RBS::Test::TypeCheckTest < Test::Unit::TestCase
  include TestHelper
  include RBS

  def test_type_check
    omit_on_truffle_ruby! "Type checking a block-less `loop` Enumerator behaves differently on TruffleRuby"
    omit_on_jruby! "Type checking a block-less `loop` Enumerator behaves differently on JRuby"

    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Array[Elem]
end

type foo = String | Integer | [String, String] | ::Array[Integer]

module M
  type t = Integer
  type s = t
end

interface _ToInt
  def to_int: () -> Integer
end
EOF
      manager.build do |env|
        typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        assert typecheck.value(3, parse_type("::foo"))
        assert typecheck.value("3", parse_type("::foo"))
        assert typecheck.value(["foo", "bar"], parse_type("::foo"))
        assert typecheck.value([1, 2, 3], parse_type("::foo"))
        refute typecheck.value(:foo, parse_type("::foo"))
        refute typecheck.value(["foo", 3], parse_type("::foo"))
        refute typecheck.value([1, 2, "3"], parse_type("::foo"))

        assert typecheck.value(Object, parse_type("singleton(::Object)"))
        assert typecheck.value(Object, parse_type("::Class"))
        refute typecheck.value(Object, parse_type("singleton(::String)"))

        assert typecheck.value(String, parse_type("singleton(::String)"))
        assert typecheck.value(String, parse_type("singleton(::Object)"))
        refute typecheck.value(String, parse_type("singleton(::Integer)"))
        refute typecheck.value(BasicObject.new, parse_type("singleton(::BasicObject)"))

        assert typecheck.value(3, parse_type("::M::t"))
        assert typecheck.value(3, parse_type("::M::s"))

        assert typecheck.value(3, parse_type("::_ToInt"))
        refute typecheck.value("3", parse_type("::_ToInt"))

        assert typecheck.value([1,2,3].each, parse_type("Enumerator[Integer, Array[Integer]]"))
        assert typecheck.value(loop, parse_type("Enumerator[nil, bot]"))
        assert typecheck.value(loop, parse_type("Enumerator[nil, untyped]"))
        refute typecheck.value(loop, parse_type("Enumerator[nil, nil]"))
        assert typecheck.value([].each, parse_type("Enumerator[String, Array[String]]"))
        assert typecheck.value([].each, parse_type("Enumerator[Integer, Array[Integer]]"))

        assert typecheck.value(true, parse_type("bool"))
        assert typecheck.value(false, parse_type("bool"))
        refute typecheck.value(nil, parse_type("bool"))
        refute typecheck.value("", parse_type("bool"))
        refute typecheck.value(BasicObject.new, parse_type("bool"))

        assert typecheck.value([1], parse_type("[Integer]"))
        refute typecheck.value([], parse_type("[Integer]"))
        refute typecheck.value([1, 2], parse_type("[Integer]"))
      end
    end
  end

  def test_type_check_interface
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
interface _NoArgs
  def f: () -> void
end
interface _PosArgs
  def f: (Integer) -> void
end
interface _OptArgs
  def f: (?Integer) -> void
end
interface _PosOptArgs
  def f: (Integer, ?String) -> void
end
interface _RestArgs
  def f: (*Integer) -> void
end
interface _TrailingArgs
  def f: (*Integer, Integer) -> void
end
interface _ReqKeyArgs
  def f: (a: Integer, b: String) -> void
end
interface _OptKeyArgs
  def f: (?a: Integer, ?b: String) -> void
end
interface _PosReqKeyArgs
  def f: (Integer a, b: Integer) -> void
end
interface _RestKeyArgs
  def f: (**Integer) -> void
end
interface _PosRestKeyArgs
  def f: (Integer, **Integer) -> void
end
interface _ReqKeyRestKeyArgs
  def f: (a: Integer, **Integer) -> void
end
interface _ReqBlockArgs
  def f: () { (Integer) -> void } -> void
end
interface _OptBlockArgs
  def f: () ?{ (Integer) -> void } -> void
end
interface _AllArgs
  def f: (Integer, ?Integer, *Integer, Integer, e: Integer, ?f: Integer, **Integer) -> void
end
interface _Overload
  def f: (Integer) -> void
          | (Integer, Integer) -> void
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)
        typecheck = Test::TypeCheck.new(
          builder: builder,
          sample_size: 100,
          unchecked_classes: []
        )

        [
          [ ->(o) { def o.f(); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(a = nil); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(*r); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(**rk); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(*r, **rk); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(...); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(a); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a = nil); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a, &b); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a, b = nil); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(*a); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a, *r); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a, **kr); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a = nil); end }, '::_OptArgs' ],
          [ ->(o) { def o.f(a, b = nil); end }, '::_PosOptArgs' ],
          [ ->(o) { def o.f(*a); end }, '::_PosOptArgs' ],
          [ ->(o) { def o.f(a, *r); end }, '::_PosOptArgs' ],
          [ ->(o) { def o.f(*r); end }, '::_RestArgs' ],
          [ ->(o) { def o.f(*r, a); end }, '::_TrailingArgs' ],
          [ ->(o) { def o.f(a:, b:); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(b:, a:); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a:, b: 1); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(*a); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(**rk); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a = {}); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a = {}, b = {}); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a: 1, b: 'b'); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(b: 'b', a: 1); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(*r); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(**rk); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(a = {}); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(a, b:); end }, '::_PosReqKeyArgs' ],
          [ ->(o) { def o.f(a, b); end }, '::_PosReqKeyArgs' ],
          [ ->(o) { def o.f(a, b = nil); end }, '::_PosReqKeyArgs' ],
          [ ->(o) { def o.f(*r); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(**rk); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(*r, **rk); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(a: nil, **rk); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(a = {}); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(a, **rk); end }, '::_PosRestKeyArgs' ],
          [ ->(o) { def o.f(a, b = {}); end }, '::_PosRestKeyArgs' ],
          [ ->(o) { def o.f(a:, **rk); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(a: nil, **rk); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(a); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(a = nil); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(*r); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(); end }, '::_ReqBlockArgs' ],
          [ ->(o) { def o.f(&b); end }, '::_ReqBlockArgs' ],
          [ ->(o) { def o.f(); end }, '::_OptBlockArgs' ],
          [ ->(o) { def o.f(&b); end }, '::_OptBlockArgs' ],
          [ ->(o) { def o.f(a, b = nil, *c, d, e:, f: nil, **g); end }, '::_AllArgs' ],
          [ ->(o) { def o.f(*r); end }, '::_AllArgs' ],
          [ ->(o) { def o.f(...); end }, '::_AllArgs' ],
          [ ->(o) { def o.f(a, b = nil); end }, '::_Overload' ],
          [ ->(o) { def o.f(a = nil, b = nil); end }, '::_Overload' ],
          [ ->(o) { def o.f(*r); end }, '::_Overload' ],
        ].each do |definer, interface|
          success = Object.new
          definer.call(success)

          yes = ArgumentChecker.new(builder: builder, interface: interface).no_argument_error?(:f) do |args, kwargs, block|
            success.f(*args, **kwargs, &block)
          end
          assert yes
          assert typecheck.value(success, parse_type(interface))
        end

        [
          [ ->(o) { def o.f(a); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(a:); end }, '::_NoArgs' ],
          [ ->(o) { def o.f(); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a, b); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a, b, *r); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a: 1); end }, '::_PosArgs' ],
          [ ->(o) { def o.f(a, &b); end }, '::_OptArgs' ],
          [ ->(o) { def o.f(); end }, '::_PosOptArgs' ],
          [ ->(o) { def o.f(a); end }, '::_PosOptArgs' ],
          [ ->(o) { def o.f(a, b); end }, '::_PosOptArgs' ],
          [ ->(o) { def o.f(); end }, '::_RestArgs' ],
          [ ->(o) { def o.f(a, *r); end }, '::_RestArgs' ],
          [ ->(o) { def o.f(*r, a); end }, '::_RestArgs' ],
          [ ->(o) { def o.f(a); end }, '::_TrailingArgs' ],
          [ ->(o) { def o.f(a, *b, c); end }, '::_TrailingArgs' ],
          [ ->(o) { def o.f(); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a:, b:, c:); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a:); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(a: 1); end }, '::_ReqKeyArgs' ],
          [ ->(o) { def o.f(); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(a); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(a:, b: 'b'); end }, '::_OptKeyArgs' ],
          [ ->(o) { def o.f(a); end }, '::_PosReqKeyArgs' ],
          [ ->(o) { def o.f(a, z:); end }, '::_PosReqKeyArgs' ],
          [ ->(o) { def o.f(); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(a); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(a:); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(a:, **rk); end }, '::_RestKeyArgs' ],
          [ ->(o) { def o.f(); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(a:); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(a, **b); end }, '::_ReqKeyRestKeyArgs' ],
          [ ->(o) { def o.f(**rk); end }, '::_PosRestKeyArgs' ],
          [ ->(o) { def o.f(); end }, '::_AllArgs' ],
          [ ->(o) { def o.f(**rk); end }, '::_AllArgs' ],
          [ ->(o) { def o.f(a, b); end }, '::_Overload' ],
          [ ->(o) { def o.f(a); end }, '::_Overload' ],
          [ ->(o) { def o.f(a = nil); end }, '::_Overload' ],
          [ ->(o) { def o.f(); end }, '::_Overload' ],
          [ ->(o) { def o.f(a, b, c); end }, '::_Overload' ],
        ].each do |definer, interface|
          failure = Object.new
          definer.call(failure)

          no = ArgumentChecker.new(builder: builder, interface: interface).no_argument_error?(:f) do |args, kwargs, block|
            failure.f(*args, **kwargs, &block)
          end
          refute no
          refute typecheck.value(failure, parse_type(interface))
        end
      end
    end
  end

  def test_type_check_instance_class
    SignatureManager.new do |manager|
      manager.build do |env|
        typecheck = Test::TypeCheck.new(
          context: Test::TypeCheck::InstanceContext.of(30),
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        assert typecheck.value(30, parse_type("instance"))
        refute typecheck.value("30", parse_type("instance"))

        assert typecheck.value(Integer, parse_type("class"))
        refute typecheck.value(String, parse_type("class"))
      end
    end
  end

  class Base; end
  class Sub < Base; end

  def test_receiver_context
    # Instance method call: `self` and `instance` are the receiver's class, `class` is its singleton class
    context = Test::TypeCheck::InstanceContext.of(Sub.new)
    assert_equal Test::TypeCheck::InstanceContext.new(Sub), context
    assert_equal Sub, context.klass
    assert_equal Sub, context.self_class
    assert_equal Sub, context.instance_class
    assert_equal Sub.singleton_class, context.class_class

    # Singleton method call: `instance` is the receiver itself, `self` and `class` are its singleton class
    context = Test::TypeCheck::SingletonContext.of(Sub)
    assert_equal Test::TypeCheck::SingletonContext.new(Sub), context
    assert_equal Sub, context.klass
    assert_equal Sub.singleton_class, context.self_class
    assert_equal Sub, context.instance_class
    assert_equal Sub.singleton_class, context.class_class

    # Works with BasicObject receivers
    context = Test::TypeCheck::InstanceContext.of(BasicObject.new)
    assert_equal BasicObject, context.klass
  end

  def test_type_check_receiver_context_on_subclass
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        singleton = Test::TypeCheck.new(context: Test::TypeCheck::SingletonContext.new(Sub), builder: builder, sample_size: 100, unchecked_classes: [])
        assert singleton.value(Sub.new, parse_type("instance"))
        refute singleton.value(Base.new, parse_type("instance"))
        assert singleton.value(Sub, parse_type("self"))
        refute singleton.value(Base, parse_type("self"))
        assert singleton.value(Sub, parse_type("class"))
        refute singleton.value(Base, parse_type("class"))

        instance = Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(Sub.new), builder: builder, sample_size: 100, unchecked_classes: [])
        assert instance.value(Sub.new, parse_type("self"))
        refute instance.value(Base.new, parse_type("self"))
        assert instance.value(Sub.new, parse_type("instance"))
        refute instance.value(Base.new, parse_type("instance"))
        assert instance.value(Sub, parse_type("class"))
        refute instance.value(Base, parse_type("class"))
      end
    end
  end

  def test_type_check_owner
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)
        method_type = parse_method_type("() -> ::String")
        trace = Test::CallTrace.new(method_name: :foo, method_call: Test::ArgumentsReturn.return(arguments: [], value: 1), block_calls: [], block_given: false)

        # The owner is the subject of the errors
        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(Sub.new), owner: Base, builder: builder, sample_size: 100, unchecked_classes: [])
        assert_equal [Base], typecheck.method_call(:foo, method_type, trace, errors: []).map(&:klass)

        # The owner defaults to the self class of the context
        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::SingletonContext.of(Sub), builder: builder, sample_size: 100, unchecked_classes: [])
        assert_equal Sub.singleton_class, typecheck.owner
      end
    end
  end

  def test_type_check_error_receiver_note
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)
        method_type = parse_method_type("() -> ::String")
        trace = Test::CallTrace.new(method_name: :foo, method_call: Test::ArgumentsReturn.return(arguments: [], value: 1), block_calls: [], block_given: false)
        messages = ->(typecheck) { typecheck.method_call(:foo, method_type, trace, errors: []).map { Test::Errors.to_string(_1) } }

        # The receiver class is noted when it differs from the owner
        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(Sub.new), owner: Base, builder: builder, sample_size: 100, unchecked_classes: [])
        assert_equal ["[RBS::Test::TypeCheckTest::Base#foo] ReturnTypeError: expected `::String` but returns `1` (receiver: RBS::Test::TypeCheckTest::Sub)"], messages[typecheck]

        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::SingletonContext.of(Sub), owner: Base.singleton_class, builder: builder, sample_size: 100, unchecked_classes: [])
        assert_equal ["[RBS::Test::TypeCheckTest::Base.foo] ReturnTypeError: expected `::String` but returns `1` (receiver: RBS::Test::TypeCheckTest::Sub)"], messages[typecheck]

        # No note when the receiver class is the owner
        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(Base.new), owner: Base, builder: builder, sample_size: 100, unchecked_classes: [])
        assert_equal ["[RBS::Test::TypeCheckTest::Base#foo] ReturnTypeError: expected `::String` but returns `1`"], messages[typecheck]

        # Anonymous classes are shown with `inspect`
        anonymous = Class.new(Base)
        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(anonymous.new), owner: Base, builder: builder, sample_size: 100, unchecked_classes: [])
        assert_equal ["[RBS::Test::TypeCheckTest::Base#foo] ReturnTypeError: expected `::String` but returns `1` (receiver: #{anonymous.inspect})"], messages[typecheck]

        # Without a context, the tag has only the method name
        typecheck = Test::TypeCheck.new(builder: builder, sample_size: 100, unchecked_classes: [])
        assert_equal ["[foo] ReturnTypeError: expected `::String` but returns `1`"], messages[typecheck]
      end
    end
  end

  def test_type_check_without_context
    SignatureManager.new do |manager|
      manager.build do |env|
        typecheck = Test::TypeCheck.new(builder: DefinitionBuilder.new(env: env), sample_size: 100, unchecked_classes: [])

        assert_nil typecheck.context
        assert_nil typecheck.self_class

        # `self`, `instance`, and `class` cannot be checked without a receiver
        assert_raises(Test::TypeCheck::NoReceiverContextError) { typecheck.value(30, parse_type("self")) }
        assert_raises(Test::TypeCheck::NoReceiverContextError) { typecheck.value(30, parse_type("instance")) }
        assert_raises(Test::TypeCheck::NoReceiverContextError) { typecheck.value(Integer, parse_type("class")) }
        assert typecheck.value(30, parse_type("::Integer"))
      end
    end
  end

  def test_type_check_legacy_classes
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)
        Test::TypeCheck.instance_variable_set(:@legacy_classes_warned, nil)

        typecheck = nil
        _, err = capture_output do
          typecheck = Test::TypeCheck.new(
            self_class: Integer,
            instance_class: Integer,
            class_class: Integer.singleton_class,
            builder: builder,
            sample_size: 100,
            unchecked_classes: []
          )
        end

        assert_match(/#{Regexp.escape(__FILE__)}:\d+: warning: `RBS::Test::TypeCheck.new` with `self_class:`, `instance_class:`, or `class_class:` is deprecated/, err)
        assert_equal Integer, typecheck.self_class
        assert_equal Integer, typecheck.owner
        assert typecheck.value(30, parse_type("self"))
        assert typecheck.value(30, parse_type("instance"))
        assert typecheck.value(Integer, parse_type("class"))

        # Warns only once
        _, err = capture_output do
          typecheck = Test::TypeCheck.new(self_class: Integer, builder: builder, sample_size: 100, unchecked_classes: [])
        end
        assert_empty err

        # `instance` and `class` default to `Object` and `Module`, as before
        assert typecheck.value("30", parse_type("instance"))
        assert typecheck.value(String, parse_type("class"))
        refute typecheck.value("30", parse_type("self"))

        assert_raises(ArgumentError) do
          Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(30), self_class: Integer, builder: builder, sample_size: 100, unchecked_classes: [])
        end
      end
    end
  end

  def test_type_check_absent
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Bar
end
EOF
      manager.build do |env|
        typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        refute typecheck.value(3, parse_type("::Bar"))
        assert typecheck.value(nil, parse_type("::Bar | nil"))
      end
    end
  end

  def test_type_check_array_sampling
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        typecheck = Test::TypeCheck.new(builder: builder, sample_size: 100, unchecked_classes: [])

        assert typecheck.value([], parse_type("::Array[::Integer]"))
        assert typecheck.value([1], parse_type("::Array[::Integer]"))
        refute typecheck.value([1,2,3] + ["a"], parse_type("::Array[::Integer]"))

        assert typecheck.value(Array.new(500, 1), parse_type("::Array[::Integer]"))
        refute typecheck.value(Array.new(99, 1) + Array.new(401, "a"), parse_type("::Array[::Integer]"))
      end
    end
  end

  def test_type_check_hash_sampling
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        typecheck = Test::TypeCheck.new(builder: builder, sample_size: 100, unchecked_classes: [])

        assert typecheck.value({}, parse_type("::Hash[::Integer, ::String]"))
        assert typecheck.value(Array.new(100) {|i| [i, i.to_s] }.to_h, parse_type("::Hash[::Integer, ::String]"))

        assert typecheck.value(Array.new(1000) {|i| [i, i.to_s] }.to_h, parse_type("::Hash[::Integer, ::String]"))
      end
    end
  end

  def test_type_check_enumerator_sampling
    omit_on_truffle_ruby! "Type checking a block-less `loop` Enumerator behaves differently on TruffleRuby"
    omit_on_jruby! "Type checking a block-less `loop` Enumerator behaves differently on JRuby"

    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        typecheck = Test::TypeCheck.new(builder: builder, sample_size: 100, unchecked_classes: [])

        assert typecheck.value([1,2,3].each, parse_type("Enumerator[Integer, Array[Integer]]"))
        assert typecheck.value(Array.new(400, 3).each, parse_type("Enumerator[Integer, Array[Integer]]"))

        refute typecheck.value((Array.new(99, 1) + Array.new(401, "a")).each, parse_type("Enumerator[Integer, Array[Integer]]"))

        assert typecheck.value(loop, parse_type("Enumerator[nil, bot]"))
      end
    end
  end

  def test_type_check_enumerator_without_iterating
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        typecheck = Test::TypeCheck.new(builder: builder, sample_size: 100, unchecked_classes: [], iterate_enumerators: false)

        log = []
        enum = Enumerator.new { |y| log << :produced; y << "a" }
        assert typecheck.value(enum, parse_type("Enumerator[String, void]"))
        assert_empty log

        # Checked by the class only
        assert typecheck.value([1, 2].each, parse_type("Enumerator[String, void]"))
        assert typecheck.value(Enumerator.new { |y| loop { y << 1 } }, parse_type("Enumerator[Integer, void]"))
        refute typecheck.value([1, 2], parse_type("Enumerator[Integer, void]"))
      end
    end
  end

  def test_sampling_handling
    SignatureManager.new do |manager|
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

          assert_sampling_check(builder, 1, [0,1,2,3,4])
          assert_sampling_check(builder, 3, [1,2,3,4,5])
          assert_sampling_check(builder, 3, [1,2,3,4,'a'])
          assert_sampling_check(builder, 3, [1,'a'])
          assert_sampling_check(builder, 100,[0,1,2,3,4])
          assert_sampling_check(builder, 100, Array.new(400) {|i| i})
          assert_sampling_check(builder, nil, [0,1,2,3,4])
      end
    end
  end

  def test_typecheck_return
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
type foo = String | Integer
EOF
      manager.build do |env|
        typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        parse_method_type("(Integer) -> String").tap do |method_type|
          errors = []
          typecheck.return :foo,
                           method_type,
                           method_type.type,
                           Test::ArgumentsReturn.exception(arguments: [1], exception: RuntimeError.new("test")),
                           errors,
                           return_error: Test::Errors::ReturnTypeError
          assert_empty errors

          errors.clear
          typecheck.return :foo,
                           method_type,
                           method_type.type,
                           Test::ArgumentsReturn.return(arguments: [1], value: "5"),
                           errors,
                           return_error: Test::Errors::ReturnTypeError
          assert_empty errors
        end

        parse_method_type("(Integer) -> bot").tap do |method_type|
          errors = []
          typecheck.return :foo,
                           method_type,
                           method_type.type,
                           Test::ArgumentsReturn.exception(arguments: [1], exception: RuntimeError.new("test")),
                           errors,
                           return_error: Test::Errors::ReturnTypeError
          assert_empty errors

          errors.clear
          typecheck.return :foo,
                           method_type,
                           method_type.type,
                           Test::ArgumentsReturn.return(arguments: [1], value: "5"),
                           errors,
                           return_error: Test::Errors::ReturnTypeError
          assert errors.any? {|error| error.is_a?(Test::Errors::ReturnTypeError) }
        end
      end
    end
  end

  def test_typecheck_return_singleton
    SignatureManager.new do |manager|
      manager.build do |env|
        typecheck = Test::TypeCheck.new(
          context: Test::TypeCheck::SingletonContext.new(Object),
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        parse_method_type("() -> Integer").tap do |method_type|
          errors = []
          typecheck.return :foo,
                           method_type,
                           method_type.type,
                           Test::ArgumentsReturn.return(arguments: [], value: 'a'),
                           errors,
                           return_error: Test::Errors::ReturnTypeError

          assert_equal 1, errors.size
          assert_equal "[Object.foo] ReturnTypeError: expected `Integer` but returns `\"a\"`", RBS::Test::Errors.to_string(errors.first)
        end
      end
    end
  end

  def test_type_check_record
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
type outer_record_type = {
  inner_record: {
    innermost_record: {
      string: String
    }
  }
}
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        typecheck = Test::TypeCheck.new(builder: builder, sample_size: 100, unchecked_classes: [])

        assert typecheck.value({foo: 'foo', bar: 0, baz: :baz }, parse_type("{:foo => String, :bar => Integer, :baz => Symbol}"))
        assert typecheck.value({foo: 'foo', bar: 0, baz: :baz }, parse_type("{foo: String, bar: Integer, baz: Symbol}"))
        refute typecheck.value({}, parse_type("{:foo => String, :bar => Integer, :baz => Symbol}"))


        assert typecheck.value({}, parse_type("{foo: String?, bar: Integer?, baz: Symbol?}"))
        assert typecheck.value({}, parse_type("{:foo => String?, :bar => Integer?, :baz => Symbol?}"))
        assert typecheck.value({foo: 'foo', bar: 0}, parse_type("{foo: String?, bar: Integer?, baz: Symbol?}"))
        assert typecheck.value({foo: 'foo', bar: 0 }, parse_type("{:foo => String?, :bar => Integer?, :baz => Symbol?}"))

        outer_record = {
          inner_record: {
            innermost_record: {string: "string"}
          }
        }

        assert typecheck.value(outer_record, parse_type('::outer_record_type'))
      end
    end
  end

  def test_typecheck_args
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
type foo = String | Integer
EOF
      manager.build do |env|
        typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        parse_method_type("(Integer) -> String").tap do |method_type|
          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [1], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert_empty errors

          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: ["1"], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert errors.any? {|error| error.is_a?(Test::Errors::ArgumentTypeError) }

          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [1, 2], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert errors.any? {|error| error.is_a?(Test::Errors::ArgumentError) }

          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [{ hello: :world }], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert errors.any? {|error| error.is_a?(Test::Errors::ArgumentTypeError) }
        end

        parse_method_type("(foo: Integer, ?bar: String, **Symbol) -> String").tap do |method_type|
          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [{ foo: 31, baz: :baz }], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert_empty errors

          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [{ foo: "foo" }], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert errors.any? {|error| error.is_a?(Test::Errors::ArgumentTypeError) }

          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [{ bar: "bar" }], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert errors.any? {|error| error.is_a?(Test::Errors::ArgumentError) }
        end

        parse_method_type("(?String, ?encoding: String) -> String").tap do |method_type|
          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [{ encoding: "ASCII-8BIT" }], value: "foo"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert_empty errors
        end

        parse_method_type("(parent: untyped, type: untyped) -> untyped").tap do |method_type|
          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [{ parent: nil, type: nil }], value: nil),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert_empty errors.map {|e| Test::Errors.to_string(e) }
        end

        parse_method_type("(Integer?, *String) -> String").tap do |method_type|
          errors = []
          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [1], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert_empty errors

          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [1, ''], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert_empty errors

          typecheck.args :foo,
                         method_type,
                         method_type.type,
                         Test::ArgumentsReturn.return(arguments: [1, '', ''], value: "1"),
                         errors,
                         type_error: Test::Errors::ArgumentTypeError,
                         argument_error: Test::Errors::ArgumentError
          assert_empty errors
        end
      end
    end
  end

  def test_is_double__rspec
    require "rspec/mocks/standalone"

    SignatureManager.new do |manager|
      manager.build do |env|
        rspec_typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: ['RSpec::Mocks::Double']
        )

        no_mock_typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        rspec_mock = RSPEC_MOCK[]

        assert rspec_typecheck.is_double? rspec_mock
        refute no_mock_typecheck.is_double? rspec_mock

        refute rspec_typecheck.is_double? 1
        refute rspec_typecheck.is_double? 'hi'
        refute rspec_typecheck.is_double? nil
      end
    end
  end

  def test_is_double__minitest
    # Minitest is optional dependency to make ruby-lsp-test-discovery work correctly.
    # Omit this test when minitest is unavailable, or `NO_MINITEST` env var is set.
    omit unless has_gem?("minitest-mock") && has_gem?("minitest")
    omit if skip_minitest?

    require "minitest/mock"

    SignatureManager.new do |manager|
      manager.build do |env|
        minitest_typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: ['Minitest::Mock']
        )

        no_mock_typecheck = Test::TypeCheck.new(
          builder: DefinitionBuilder.new(env: env),
          sample_size: 100,
          unchecked_classes: []
        )

        minitest_mock = ::Minitest::Mock.new

        assert minitest_typecheck.is_double? minitest_mock
        refute no_mock_typecheck.is_double? minitest_mock

        refute minitest_typecheck.is_double? 1
        refute minitest_typecheck.is_double? 'hi'
        refute minitest_typecheck.is_double? nil
      end
    end
  end

  def test_type_overload
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Foo
  def foo: () -> String
         | (Integer) -> String

  def bar: () -> String
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(Object.new), builder: builder, sample_size: 100, unchecked_classes: [])

        builder.build_instance(type_name("::Foo")).tap do |foo|
          typecheck.overloaded_call(
            foo.methods[:foo],
            :foo,
            Test::CallTrace.new(
              method_name: :foo,
              method_call: Test::ArgumentsReturn.return(
                arguments: [],
                value: "foo"
              ),
              block_calls: [],
              block_given: false
            ),
            errors: []
          ).tap do |errors|
            assert_empty errors
          end

          typecheck.overloaded_call(
            foo.methods[:bar],
            "#bar",
            Test::CallTrace.new(
              method_name: :bar,
              method_call: Test::ArgumentsReturn.return(
                arguments: [],
                value: 30
              ),
              block_calls: [],
              block_given: false
            ),
            errors: []
          ).tap do |errors|
            assert_equal 1, errors.size
            assert_instance_of RBS::Test::Errors::ReturnTypeError, errors[0]
          end

          begin
            RBS.logger_output = logger = StringIO.new
            typecheck.overloaded_call(
              foo.methods[:foo],
              :foo,
              Test::CallTrace.new(
                method_name: :foo,
                method_call: Test::ArgumentsReturn.return(
                  arguments: [3],
                  value: 30
                ),
                block_calls: [],
                block_given: false
              ),
              errors: []
            ).tap do |errors|
              assert_equal 1, errors.size
              assert_instance_of RBS::Test::Errors::UnresolvedOverloadingError, errors[0]
              assert_include logger.string, '[Object#foo] UnresolvedOverloadingError method_type=`() -> ::String` details=["ArgumentError: expected method type () -> ::String", "ReturnTypeError: expected `::String` but returns `30`"], method_type=`(::Integer) -> ::String` details=["ReturnTypeError: expected `::String` but returns `30`"]'
            end
          ensure
            RBS.logger_output = nil
          end
        end
      end
    end
  end

  def test_type_overload_implicitly_returns_nil
    SignatureManager.new do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Foo
  def one: %a{implicitly-returns-nil} (Integer) -> String

  def two: %a{implicitly-returns-nil} (Integer) -> String
         | (Integer) { () -> void } -> self

  %a{implicitly-returns-nil}
  def three: (Integer) -> String

  def four: (Integer) -> String
end
EOF
      manager.build do |env|
        builder = DefinitionBuilder.new(env: env)

        typecheck = Test::TypeCheck.new(context: Test::TypeCheck::InstanceContext.of(Object.new), builder: builder, sample_size: 100, unchecked_classes: [])

        builder.build_instance(type_name("::Foo")).tap do |foo|
          call = ->(name) do
            typecheck.overloaded_call(
              foo.methods[name],
              name,
              Test::CallTrace.new(
                method_name: name,
                method_call: Test::ArgumentsReturn.return(arguments: [1], value: nil),
                block_calls: [],
                block_given: false
              ),
              errors: []
            )
          end

          assert_empty call[:one]
          assert_empty call[:two]
          assert_empty call[:three]

          call[:four].tap do |errors|
            assert_equal 1, errors.size
            assert_instance_of RBS::Test::Errors::ReturnTypeError, errors[0]
          end
        end
      end
    end
  end
end
