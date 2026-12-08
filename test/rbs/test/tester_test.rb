require "test_helper"
require "delegate"
require "rbs/test"

class RBS::Test::TesterTest < Test::Unit::TestCase
  include TestHelper

  ArgumentsReturn = RBS::Test::ArgumentsReturn
  CallTrace = RBS::Test::CallTrace

  def test_method_call_tester
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Hello
  attr_reader x: Integer
  attr_reader y: Integer

  def initialize: (x: Integer, y: Integer) -> void

  def move: (?x: Integer, ?y: Integer) -> void
end
EOF
      manager.build do |env, path|
        builder = RBS::DefinitionBuilder.new(env: env)
        definition = builder.build_instance(type_name("::Hello"))

        checker = RBS::Test::Tester::MethodCallTester.new(Object, builder, definition, kind: :instance, sample_size: 100, unchecked_classes: [])

        # No type error detected
        checker.call(
          Object.new,
          CallTrace.new(
            method_name: :move,
            method_call: ArgumentsReturn.return(arguments: [{ x: 1 }], value: nil),
            block_calls: [],
            block_given: false
          )
        )

        # Type error detected
        assert_raises RBS::Test::Tester::TypeError do
          checker.call(
            Object.new,
            CallTrace.new(
              method_name: :move,
              method_call: ArgumentsReturn.return(arguments: [1, 2], value: nil),
              block_calls: [],
              block_given: false
            )
          )
        end
      end
    end
  end

  def test_returned_enumerator_is_not_iterated
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
class Producer
  def chunks: () -> Enumerator[String, void]
end
EOF
      manager.build do |env, path|
        builder = RBS::DefinitionBuilder.new(env: env)
        definition = builder.build_instance(type_name("::Producer"))

        checker = RBS::Test::Tester::MethodCallTester.new(Object, builder, definition, kind: :instance, sample_size: 100, unchecked_classes: [])

        # An enumerator that takes its elements from a queue, like one reading from a socket
        queue = %w[a b c]
        chunks = Enumerator.new do |y|
          while (chunk = queue.shift)
            y << chunk
          end
        end

        checker.call(
          Object.new,
          CallTrace.new(
            method_name: :chunks,
            method_call: ArgumentsReturn.return(arguments: [], value: chunks),
            block_calls: [],
            block_given: false
          )
        )

        assert_equal %w[a b c], queue
        assert_equal %w[a b c], chunks.to_a
      end
    end
  end

  class Foo
  end

  # See also https://github.com/ruby/rbs/issues/1636
  def test_redefine_class
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module RBS
  module Test
    module TesterTest
      class Foo
        def foo: (Foo) -> void
      end
    end
  end
end
EOF
      manager.build do |env, path|
        builder = RBS::DefinitionBuilder.new(env: env)
        definition = builder.build_instance(type_name("::RBS::Test::TesterTest::Foo"))

        checker = RBS::Test::Tester::MethodCallTester.new(Object, builder, definition, kind: :instance, sample_size: 100, unchecked_classes: [])

        checker.call(
          Object.new,
          CallTrace.new(
            method_name: :foo,
            method_call: ArgumentsReturn.return(arguments: [Foo.new], value: nil),
            block_calls: [],
            block_given: false
          )
        )

        self.class.send(:remove_const, :Foo)
        self.class.const_set(:Foo, Class.new)

        checker.call(
          Object.new,
          CallTrace.new(
            method_name: :foo,
            method_call: ArgumentsReturn.return(arguments: [Foo.new], value: nil),
            block_calls: [],
            block_given: false
          )
        )
      end
    end
  end

  class Base
  end

  class Sub < Base
  end

  def test_self_and_instance_types_on_subclass_receiver
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module RBS
  module Test
    module TesterTest
      class Base
        def self.make: () -> instance
        def self.itself: () -> self
        def copy: () -> self
        def klass: () -> class
      end
      class Sub < Base
      end
    end
  end
end
EOF
      manager.build do |env, path|
        builder = RBS::DefinitionBuilder.new(env: env)

        singleton_checker = RBS::Test::Tester::MethodCallTester.new(
          Base.singleton_class, builder, builder.build_singleton(type_name("::RBS::Test::TesterTest::Base")),
          kind: :singleton, sample_size: 100, unchecked_classes: []
        )
        instance_checker = RBS::Test::Tester::MethodCallTester.new(
          Base, builder, builder.build_instance(type_name("::RBS::Test::TesterTest::Base")),
          kind: :instance, sample_size: 100, unchecked_classes: []
        )

        returning = ->(name, value) {
          CallTrace.new(method_name: name, method_call: ArgumentsReturn.return(arguments: [], value: value), block_calls: [], block_given: false)
        }

        # `instance` is the receiver class of a singleton method call
        singleton_checker.call(Sub, returning[:make, Sub.new])
        error = assert_raises RBS::Test::Tester::TypeError do
          singleton_checker.call(Sub, returning[:make, Base.new])
        end
        # The hooked class is the subject of the error, and the receiver class is noted
        assert_match(/\ATypeError: \[RBS::Test::TesterTest::Base\.make\] ReturnTypeError: .* \(receiver: RBS::Test::TesterTest::Sub\)\z/, error.message)
        assert_raises RBS::Test::Tester::TypeError do
          singleton_checker.call(Base, returning[:make, 1])
        end

        # `self` in a singleton method is the receiver class itself
        singleton_checker.call(Sub, returning[:itself, Sub])
        assert_raises RBS::Test::Tester::TypeError do
          singleton_checker.call(Sub, returning[:itself, Base])
        end

        # `self` in an instance method is the receiver's class
        instance_checker.call(Sub.new, returning[:copy, Sub.new])
        assert_raises RBS::Test::Tester::TypeError do
          instance_checker.call(Sub.new, returning[:copy, Base.new])
        end

        # `class` in an instance method is the singleton class of the receiver's class
        instance_checker.call(Sub.new, returning[:klass, Sub])
        assert_raises RBS::Test::Tester::TypeError do
          instance_checker.call(Sub.new, returning[:klass, Base])
        end
      end
    end
  end

  module Factory
    def build = nil
    def me = self
  end

  class Widget
    extend Factory
    include Factory
  end

  def test_self_and_instance_types_in_module
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module RBS
  module Test
    module TesterTest
      module Factory
        def build: () -> instance
        def me: () -> self
      end
      class Widget
        extend Factory
        include Factory
      end
    end
  end
end
EOF
      manager.build do |env|
        builder = RBS::DefinitionBuilder.new(env: env)

        checker = RBS::Test::Tester::MethodCallTester.new(
          Factory, builder, builder.build_instance(type_name("::RBS::Test::TesterTest::Factory")),
          kind: :instance, sample_size: 100, unchecked_classes: []
        )

        returning = ->(name, value) {
          CallTrace.new(method_name: name, method_call: ArgumentsReturn.return(arguments: [], value: value), block_calls: [], block_given: false)
        }

        # Called on an instance of a class that includes the module
        checker.call(Widget.new, returning[:build, Widget.new])
        checker.call(Widget.new, returning[:me, Widget.new])
        error = assert_raises RBS::Test::Tester::TypeError do
          checker.call(Widget.new, returning[:build, Object.new])
        end
        # The hooked module is the subject of the error, and the receiver class is noted
        assert_match(/\ATypeError: \[RBS::Test::TesterTest::Factory#build\] ReturnTypeError: .* \(receiver: RBS::Test::TesterTest::Widget\)\z/, error.message)

        # Called on a class that extends the module: `instance` is the class, and `self` is the class itself
        checker.call(Widget, returning[:build, Widget.new])
        checker.call(Widget, returning[:me, Widget])
        assert_raises RBS::Test::Tester::TypeError do
          checker.call(Widget, returning[:build, Object.new])
        end
        assert_raises RBS::Test::Tester::TypeError do
          checker.call(Widget, returning[:me, Factory])
        end

        # A module included in `Class` is called on a class as an instance method, so `self` is a `Class`
        kernel_checker = RBS::Test::Tester::MethodCallTester.new(
          Kernel, builder, builder.build_instance(type_name("::Kernel")),
          kind: :instance, sample_size: 100, unchecked_classes: []
        )
        kernel_checker.call(Widget, returning[:dup, Widget.dup])
        assert_raises RBS::Test::Tester::TypeError do
          kernel_checker.call(Widget, returning[:dup, Widget.new])
        end
      end
    end
  end

  class Shape
    def self.build(*args) = new(*args)
  end

  class Circle < Shape
  end

  # No signature
  class Square < Shape
  end

  class Stream
    def path = nil
  end

  class FileStream < Stream
  end

  class Connection
    def initialize(host, port) = nil
  end

  class SecureConnection < Connection
    def initialize(host) = super(host, 443)
  end

  class Gadget
    extend Factory
  end

  def test_signature_of_receiver_class
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module RBS
  module Test
    module TesterTest
      class Shape
        def self.build: () -> instance
      end
      class Circle < Shape
        def self.build: (Float radius) -> instance
      end
      class Stream
        def path: () -> String?
      end
      class FileStream < Stream
        def path: () -> String
      end
      class Connection
        def initialize: (String host, Integer port) -> void
      end
      class SecureConnection < Connection
        def initialize: (String host) -> void
      end
      module Factory
        def build: () -> instance
        def me: () -> self
      end
      class Gadget
        extend Factory
        def self.build: (Integer) -> instance
      end
    end
  end
end
EOF
      manager.build do |env|
        builder = RBS::DefinitionBuilder.new(env: env)

        shape_checker = RBS::Test::Tester::MethodCallTester.new(
          Shape.singleton_class, builder, builder.build_singleton(type_name("::RBS::Test::TesterTest::Shape")),
          kind: :singleton, sample_size: 100, unchecked_classes: []
        )
        stream_checker = RBS::Test::Tester::MethodCallTester.new(
          Stream, builder, builder.build_instance(type_name("::RBS::Test::TesterTest::Stream")),
          kind: :instance, sample_size: 100, unchecked_classes: []
        )
        connection_checker = RBS::Test::Tester::MethodCallTester.new(
          Connection, builder, builder.build_instance(type_name("::RBS::Test::TesterTest::Connection")),
          kind: :instance, sample_size: 100, unchecked_classes: []
        )
        factory_checker = RBS::Test::Tester::MethodCallTester.new(
          Factory, builder, builder.build_instance(type_name("::RBS::Test::TesterTest::Factory")),
          kind: :instance, sample_size: 100, unchecked_classes: []
        )

        call = ->(name, args, value) {
          CallTrace.new(method_name: name, method_call: ArgumentsReturn.return(arguments: args, value: value), block_calls: [], block_given: false)
        }

        # `Circle.build` runs `Shape.build`, and is checked with the signature of `Circle.build`
        shape_checker.call(Circle, call[:build, [1.5], Circle.new])
        error = assert_raises RBS::Test::Tester::TypeError do
          shape_checker.call(Circle, call[:build, [], Circle.new])
        end
        assert_equal "TypeError: [RBS::Test::TesterTest::Circle.build] ArgumentError: expected method type (::Float radius) -> instance", error.message

        # The receiver class itself
        shape_checker.call(Shape, call[:build, [], Shape.new])
        assert_raises RBS::Test::Tester::TypeError do
          shape_checker.call(Shape, call[:build, [1.5], Shape.new])
        end

        # Classes without signature use the signature of the nearest superclass that has one
        shape_checker.call(Square, call[:build, [], Square.new])
        anonymous_circle = Class.new(Circle)
        shape_checker.call(anonymous_circle, call[:build, [1.5], anonymous_circle.new])
        assert_raises RBS::Test::Tester::TypeError do
          shape_checker.call(anonymous_circle, call[:build, [], anonymous_circle.new])
        end

        # The narrower return type of the subclass is checked
        stream_checker.call(Stream.new, call[:path, [], nil])
        stream_checker.call(FileStream.new, call[:path, [], "foo.txt"])
        error = assert_raises RBS::Test::Tester::TypeError do
          stream_checker.call(FileStream.new, call[:path, [], nil])
        end
        assert_match(/\ATypeError: \[RBS::Test::TesterTest::FileStream#path\] ReturnTypeError: /, error.message)

        # Called via `super` from a singleton method or an extended module of the receiver
        stream = FileStream.new
        def stream.path = super || "default"
        stream_checker.call(stream, call[:path, [], nil])
        stream = FileStream.new.extend(Module.new { def path = super || "default" })
        stream_checker.call(stream, call[:path, [], nil])

        # Called via `super` from the implementation of the subclass, so it's checked with the signature of the superclass
        connection_checker.call(SecureConnection.allocate, call[:initialize, ["example.com", 443], nil])
        assert_raises RBS::Test::Tester::TypeError do
          connection_checker.call(SecureConnection.allocate, call[:initialize, ["example.com"], nil])
        end

        # A module extended to a class uses the singleton signature of the class
        factory_checker.call(Gadget, call[:build, [1], Gadget.new])
        assert_raises RBS::Test::Tester::TypeError do
          factory_checker.call(Gadget, call[:build, [], Gadget.new])
        end
        factory_checker.call(Gadget, call[:me, [], Gadget])
      end
    end
  end

  def test_broken_signature_of_receiver_class
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module RBS
  module Test
    module TesterTest
      class Shape
        def self.build: () -> instance
      end
      class Circle < Shape
        include NoSuchModule
        def self.build: (Float radius) -> instance
      end
    end
  end
end
EOF
      manager.build do |env|
        builder = RBS::DefinitionBuilder.new(env: env)

        checker = RBS::Test::Tester::MethodCallTester.new(
          Shape.singleton_class, builder, builder.build_singleton(type_name("::RBS::Test::TesterTest::Shape")),
          kind: :singleton, sample_size: 100, unchecked_classes: []
        )
        call = ->(args, value) {
          CallTrace.new(method_name: :build, method_call: ArgumentsReturn.return(arguments: args, value: value), block_calls: [], block_given: false)
        }

        # The definition of `Circle` can't be built, so it's checked with the signature of `Shape.build`
        checker.call(Circle, call[[], Circle.new])
        assert_raises RBS::Test::Tester::TypeError do
          checker.call(Circle, call[[1.5], Circle.new])
        end
      end
    end
  end

  def test_skip_annotation_on_signature_of_receiver_class
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module RBS
  module Test
    module TesterTest
      class Shape
        def self.build: () -> instance
      end
      class Circle < Shape
        %a{rbs:test:skip} def self.build: (Float radius) -> instance
      end
    end
  end
end
EOF
      manager.build do |env|
        builder = RBS::DefinitionBuilder.new(env: env)

        checker = RBS::Test::Tester::MethodCallTester.new(
          Shape.singleton_class, builder, builder.build_singleton(type_name("::RBS::Test::TesterTest::Shape")),
          kind: :singleton, sample_size: 100, unchecked_classes: []
        )
        call = ->(args, value) {
          CallTrace.new(method_name: :build, method_call: ArgumentsReturn.return(arguments: args, value: value), block_calls: [], block_given: false)
        }

        # Not checked, even with the signature of `Shape.build`
        checker.call(Circle, call[[:not_a_float], 1])

        assert_raises RBS::Test::Tester::TypeError do
          checker.call(Shape, call[[1.5], Shape.new])
        end
      end
    end
  end

  class Response < Delegator
    attr_accessor :data

    def initialize(data)
      @data = data
    end

    def __getobj__
      @data
    end
  end

  class Data < Struct.new(:foo)
  end

  def test_delegator
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = <<EOF
module RBS
  module Test
    module TesterTest
      interface _Response
        def data: () -> Data
        def foo: () -> Integer
      end
      class Foo
        def get_response: () -> _Response
      end
      class Data
        def foo: () -> Integer
      end
    end
  end
end
EOF
      manager.build do |env, path|
        builder = RBS::DefinitionBuilder.new(env: env)
        definition = builder.build_instance(type_name("::RBS::Test::TesterTest::Foo"))
        value = Response.new(Data.new(42))
        checker = RBS::Test::Tester::MethodCallTester.new(Object, builder, definition, kind: :instance, sample_size: 100, unchecked_classes: [])
        checker.call(
          Object.new,
          CallTrace.new(
            method_name: :get_response,
            method_call: ArgumentsReturn.return(arguments: [], value: value),
            block_calls: [],
            block_given: false
          )
        )
      end
    end
  end
end
