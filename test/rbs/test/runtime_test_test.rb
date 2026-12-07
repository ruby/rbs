require "test_helper"
require "rbs/test"
require "logger"

class RBS::Test::RuntimeTestTest < Test::Unit::TestCase
  omit_on_truffle_ruby! "`rbs test` relies on `TracePoint` `:end` event, which is not supported on TruffleRuby"
  omit_on_jruby! "`rbs test` relies on `TracePoint` `:end` event, which is not supported on JRuby"

  include TestHelper

  def test_runtime_success
    output = assert_test_success()
    assert_match("Setting up hooks for ::Hello", output)
    refute_match(/#{Regexp.escape("No type checker was installed!")}/, output)
  end

  def test_runtime_test_with_sample_size
    assert_test_success(other_env: {"RBS_TEST_SAMPLE_SIZE" => '30'})
    assert_test_success(other_env: {"RBS_TEST_SAMPLE_SIZE" => '100'})
    assert_test_success(other_env: {"RBS_TEST_SAMPLE_SIZE" => 'ALL'})
  end

  def test_runtime_test_error_with_invalid_sample_size
    # Skip this test if running under Valgrind because `RUBY_FREE_AT_EXIT` has a bug.
    # See: https://bugs.ruby-lang.org/issues/21173
    omit if ENV["RUBY_MEMCHECK_RUNNING"]

    string_err_msg = refute_test_success(other_env: {"RBS_TEST_SAMPLE_SIZE" => 'yes'})
    assert_match(/E, .+ ERROR -- rbs: Sample size should be a positive integer: `.+`\n/, string_err_msg)

    zero_err_msg = refute_test_success(other_env: {"RBS_TEST_SAMPLE_SIZE" => '0'})
    assert_match(/E, .+ ERROR -- rbs: Sample size should be a positive integer: `.+`\n/, zero_err_msg)

    negative_err_msg = refute_test_success(other_env: {"RBS_TEST_SAMPLE_SIZE" => '-1'})
    assert_match(/E, .+ ERROR -- rbs: Sample size should be a positive integer: `.+`\n/, negative_err_msg)
  end

  def run_runtime_test(other_env:, rbs_content: nil, ruby_content: nil)
    SignatureManager.new(system_builtin: true) do |manager|
      manager.files[Pathname("foo.rbs")] = rbs_content || <<EOF
class Hello
  attr_reader x: Integer
  attr_reader y: Integer

  def initialize: (x: Integer, y: Integer) -> void

  def move: (?x: Integer, ?y: Integer) -> void
end
EOF

      manager.build do |env, path|
        (path + "sample.rb").write(ruby_content || <<RUBY)
class Hello
  attr_reader :x, :y

  def initialize(x:, y:)
    @x = x
    @y = y
  end

  def move(x: 0, y: 0)
    @x += x
    @y += y
  end
end

hello = Hello.new(x: 0, y: 10)
RUBY

        env = {
          "BUNDLE_GEMFILE" => File.join(__dir__, "../../../Gemfile"),
          "RBS_TEST_TARGET" => "::Hello",
          "RBS_TEST_OPT" => "-I./foo.rbs"
        }
        command_line = if ENV['RUBY']
                         [ENV['RUBY'], "-I#{__dir__}/../../../lib", "-EUTF-8", "-rrbs/test/setup", "sample.rb"]
                       else
                         [RbConfig.ruby, "-rbundler/setup", "-rrbs/test/setup", "sample.rb"]
                       end

        _out, err, status = Open3.capture3(env.merge(other_env), *command_line, chdir: path.to_s)

        return [err, status]
      end
    end
  end

  def assert_test_success(other_env: {}, rbs_content: nil, ruby_content: nil)
    err, status = run_runtime_test(other_env: other_env, rbs_content: rbs_content, ruby_content: ruby_content)
    assert_predicate status, :success?, err
    err
  end

  def refute_test_success(other_env: {}, rbs_content: nil, ruby_content: nil)
    err, status = run_runtime_test(other_env: other_env, rbs_content: rbs_content, ruby_content: ruby_content)
    refute_predicate status, :success?, err
    err
  end

  def test_test_target
    # Skip this test if running under Valgrind because `RUBY_FREE_AT_EXIT` has a bug.
    # See: https://bugs.ruby-lang.org/issues/21173
    omit if ENV["RUBY_MEMCHECK_RUNNING"]
    output = refute_test_success(other_env: { "RBS_TEST_TARGET" => nil })
    assert_match "test/setup handles the following environment variables:", output
  end

  def test_no_test_install
    output = assert_test_success(other_env: { "RBS_TEST_TARGET" => "NO_SUCH_CLASS", "RBS_TEST_LOGLEVEL" => "debug" })
    refute_match(/#{Regexp.escape("Setting up hooks for ::Hello")}/, output)
    assert_match(/#{Regexp.escape("No type checker was installed!")}/, output)
  end

  def test_name_override
    output = assert_test_success(ruby_content: <<RUBY, other_env: { "RBS_TEST_LOGLEVEL" => "debug" })
class TestClass
  def self.name
    raise
  end
end
RUBY
    assert_match "No type checker was installed!", output
  end

  def test_open_decls
    output = refute_test_success(ruby_content: <<RUBY, rbs_content: <<RBS)
class Hello
end

class Hello
  def world
  end
end

Hello.new.world(3)
RUBY
class Hello
  def world: () -> void
end
RBS

    assert_match(/TypeError: \[Hello#world\]/, output)
  end

  def test_minitest
    omit unless has_gem?("minitest-mock") && has_gem?("minitest")
    omit if skip_minitest?

    assert_test_success(other_env: { 'RBS_TEST_TARGET' => 'Foo', 'RBS_TEST_DOUBLE_SUITE' => 'minitest' }, rbs_content: <<RBS, ruby_content: <<RUBY)
class Foo
  def foo: (Integer) -> void
end
RBS

class Foo
  def foo(integer)
  end
end

require "minitest/autorun"
require "minitest/mock"

class FooTest < Minitest::Test
  def test_foo_mock
    # Confirm if mock is correctly ignored.
    Foo.new.foo(::Minitest::Mock.new)
  end

  def test_no_foo
    # Confirm if RBS runtime test raises errors when unexpected object is given.
    assert_raises RBS::Test::Tester::TypeError do
      Foo.new.foo("")
    end
  end
end
RUBY
  end

  def test_rspec
    omit unless has_gem?("rspec")

    assert_test_success(other_env: { "RBS_TEST_TARGET" => 'Foo', "RBS_TEST_DOUBLE_SUITE" => 'rspec' }, rbs_content: <<RBS, ruby_content: <<RUBY)
class Foo
  def foo: (Integer) -> void
end
RBS

class Foo
  def foo(integer)
  end
end

require 'rspec'

RSpec::Core::Runner.autorun

describe 'Foo' do
  describe "#foo" do
    it "accepts doubles" do
      # Confirm if double is correctly ignored.
      Foo.new.foo(double('foo'))
    end

    it "does not accept non_integers" do
      # Confirm if RBS runtime test raises errors when unexpected object is given.
      expect { Foo.new.foo("") }.to raise_error(RBS::Test::Tester::TypeError)
    end
  end
end
RUBY
  end

  def test_instance_eval
    assert_test_success(other_env: { 'RBS_TEST_TARGET' => 'Foo' }, rbs_content: <<RBS, ruby_content: <<RUBY)
class Foo
  def foo: (Integer) { (Integer) -> Integer } -> Integer
end
RBS

class Foo
  def foo(integer, &block)
    integer.instance_eval(&block)
  end
end

Foo.new.foo(10) do
  self + 3
end
RUBY
  end

  def test_super
    assert_test_success(other_env: { 'RBS_TEST_TARGET' => 'Foo,Bar' }, rbs_content: <<RBS, ruby_content: <<'RUBY')
class Foo
  def foo: (Integer) -> void
end

class Bar
  def foo: (Integer) -> void
end
RBS

class Foo
  def foo(x)
    ::RBS.logger.error("Foo#foo")
    puts "Foo#foo: x=#{x}"
  end
end

class Bar < Foo
  def foo(x)
    ::RBS.logger.error("Bar#foo")
    puts "Bar#foo: x=#{x}"
    super
  end
end

Bar.new.foo(30)
RUBY
  end

  def test_block_keywords
    assert_test_success(other_env: { 'RBS_TEST_TARGET' => 'A' }, rbs_content: <<RBS, ruby_content: <<'RUBY')
class A
  def call: (untyped) { (untyped) -> void } -> void
end
RBS

class A
  def call(val, &block)
    yield(value: val)
  end
end

A.new.call("foo") {|value:| puts value }
RUBY
  end

  def test_method_curry
    assert_test_success(other_env: { 'RBS_TEST_TARGET' => "A" }, rbs_content: <<RBS, ruby_content: <<'RUBY')
class A
  def on_object: (Integer, String) -> void
end
RBS
class A
  def on_object(x, y)
    pp(x: x, y: y)
  end
end

STDOUT.puts A.new.method(:on_object).curry[1][""]
RUBY
  end

  def test_missing_required_args
    output = refute_test_success(ruby_content: <<RUBY, rbs_content: <<RBS)
class Hello
  def world(x)
  end
end

Hello.new.world()
RUBY
class Hello
  def world: (Integer) -> void
end
RBS

    # Ruby's standard ArgumentError is raised if required argument is not given.
    assert_match(/\(ArgumentError\)/, output)
  end

  def test_method_callbacks
    assert_test_success(other_env: { 'RBS_TEST_TARGET' => "Callbacks" }, rbs_content: <<RBS, ruby_content: <<'RUBY')
module Callbacks
  def on: (Symbol) { (*untyped) -> void } -> void
  def emit: (Symbol event, *untyped args) ?{ (*untyped) -> void } -> void
end
RBS
module Callbacks
  def on(e, &block)
    (@callbacks[e] ||= []) << block
  end

  def emit(e, *args, &block)
    @callbacks[e].each do |callable|
      callable.call(*args, &block)
    end
  end
end

class A
  def initialize
    @callbacks = {}
  end

  include Callbacks

  def bar(&block)
    emit(:bar, &block)
  end
end

a = A.new
a.on(:bar) { |*args, &block| puts "bar: #{args}"; block.call(self) }
a.emit(:bar, 1, 2) { |a| "this is A: #{a}" }
RUBY
  end

  def test_basic_object_subclass
    rbs = <<RBS
class Proxy < BasicObject
  def size: () -> Integer

  def each: () { (Integer) -> void } -> Integer
end
RBS

    assert_test_success(other_env: { "RBS_TEST_TARGET" => "Proxy" }, rbs_content: rbs, ruby_content: <<RUBY)
class Proxy < BasicObject
  def size = 1

  def each
    yield 1
    2
  end
end

::Kernel.raise unless Proxy.new.size == 1
::Kernel.raise unless Proxy.new.each { } == 2
RUBY

    output = refute_test_success(other_env: { "RBS_TEST_TARGET" => "Proxy" }, rbs_content: rbs, ruby_content: <<RUBY)
class Proxy < BasicObject
  def size = "1"
end

Proxy.new.size
RUBY
    assert_match(/TypeError: \[Proxy#size\] ReturnTypeError: expected `::Integer` but returns `"1"`/, output)
  end

  def test_core_class_integer
    output = assert_test_success(other_env: { "RBS_TEST_TARGET" => "Integer" }, rbs_content: <<RBS, ruby_content: <<RUBY)
class Integer
  def double: () -> Integer
end
RBS
class Integer
  def double = self * 2
end

raise unless 21.double == 42
RUBY
    assert_match(/Setting up method hook in #double/, output)
  end

  def test_core_class_hash
    output = assert_test_success(other_env: { "RBS_TEST_TARGET" => "Hash" }, rbs_content: <<RBS, ruby_content: <<RUBY)
class Hash[unchecked out K, unchecked out V]
  def double_values: () -> Hash[K, V]
end
RBS
class Hash
  def double_values = transform_values { _1 * 2 }
end

raise unless { a: 1 }.double_values == { a: 2 }
RUBY
    assert_match(/Setting up method hook in #double_values/, output)
  end

  def test_core_class_method_called_in_method_under_test
    # `Integer#+` called inside `Integer#add_coercible` is checked, and the call doesn't match `Integer#+`'s overloads
    output = refute_test_success(other_env: { "RBS_TEST_TARGET" => "Integer" }, rbs_content: <<RBS, ruby_content: <<RUBY)
class Integer
  def add_coercible: () -> Integer
end
RBS
class Coercible
  def coerce(other) = [other, 2]
end

class Integer
  def add_coercible = self + Coercible.new
end

1.add_coercible
RUBY
    assert_match(/TypeError: \[Integer#\+\] UnresolvedOverloadingError/, output)
  end

  def test_signature_of_receiver_class
    # `Circle.build` runs `Shape.build`, and is checked with `Circle.build`'s signature
    assert_test_success(other_env: { "RBS_TEST_TARGET" => "Shape,Circle" }, rbs_content: <<RBS, ruby_content: <<RUBY)
class Shape
  def self.build: () -> instance
  def initialize: () -> void
end

class Circle < Shape
  def self.build: (Float radius) -> instance
  def initialize: (Float radius) -> void
end
RBS
class Shape
  def self.build(*args) = new(*args)
  def initialize(*) = nil
end

class Circle < Shape
  def initialize(radius) = @radius = radius
end

raise unless Circle.build(1.5).is_a?(Circle)
raise unless Shape.build.is_a?(Shape)
RUBY

    # `File.open` runs `IO.open`, and is checked with `File.open`'s signature
    assert_test_success(other_env: { "RBS_TEST_TARGET" => "IO" }, rbs_content: "", ruby_content: <<RUBY)
class IO
end

File.open(__FILE__) { }
RUBY
  end

  def test_unhookable_method
    output = assert_test_success(other_env: { "RBS_TEST_TARGET" => "UnboundMethod" }, rbs_content: <<RBS, ruby_content: <<RUBY)
class UnboundMethod
  def arity_plus_one: () -> Integer
end
RBS
class UnboundMethod
  def arity_plus_one = arity + 1
end

raise unless Integer.instance_method(:+).arity_plus_one == 2
RUBY
    assert_match(/Skipping #bind_call because `rbs test` calls it to run hooks/, output)
    refute_match(/Setting up method hook in #bind_call/, output)
    assert_match(/Setting up method hook in #arity_plus_one/, output)
  end

  def test_block_arg
    assert_test_success(ruby_content: <<RUBY, rbs_content: <<RBS)
class Hello
  def world(block)
  end
end

Hello.new.world(123)
RUBY
class Hello
  def world: (Integer) -> void
end
RBS
  end

  def test_String
    assert_test_success(
      other_env: { "RBS_TEST_TARGET" => "String" },
      ruby_content: <<RUBY
class String
end
RUBY
    )
  end

  def test__untyped_block
    assert_test_success(
      other_env: { "RBS_TEST_TARGET" => "::Base,::DSL::ParameterBuilder" },
      rbs_content: <<RBS, ruby_content: <<RUBY
class Base
  def self.parameter: (Symbol) ?{ () [self: DSL::ParameterBuilder] -> void } -> void

  def self.parameter_builder: () -> DSL::ParameterBuilder
end

module DSL
  class ParameterBuilder
    def define: (Symbol) ?{ () [self: self] -> void } -> self

    def build!: () -> void

    def description: (String) -> void

    alias desc description
  end
end
RBS
class Base
  class << self
    def parameter(parameter_name, &)
      parameter_builder.define(parameter_name, &).build!
    end

    private

    def parameter_builder
      @parameter_builder ||= DSL::ParameterBuilder.new()
    end
  end
end

module DSL
  class ParameterBuilder
    def define(parameter_name, &)
      instance_exec(&) if block_given?
      self
    end

    def build!
    end

    def description(description_string)
      self
    end
    alias desc description
  end
end

Base.parameter(:foo) do
  desc "Some message here"
end
RUBY
    )
  end
end
