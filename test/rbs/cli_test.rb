require "test_helper"
require "stringio"
require "rbs/cli"

class RBS::CliTest < Test::Unit::TestCase
  include TestHelper

  CLI = RBS::CLI

  def stdout
    @stdout ||= StringIO.new
  end

  def stderr
    @stderr ||= StringIO.new
  end

  def assert_cli_success(exit_status = nil, &)
    exit_status ||= yield
    assert_instance_of Integer, exit_status
    assert_predicate exit_status, :zero?, "Expected CLI to succeed, but it failed with status: #{exit_status.inspect}"
  end

  def refute_cli_success(exit_status = nil, &)
    exit_status ||= yield
    assert_instance_of Integer, exit_status
    assert_predicate exit_status, :nonzero?, "Expected CLI to succeed, but it failed with status: #{exit_status.inspect}"
  end

  # Command to run `bundle` with the Ruby running the tests
  #
  # The `bundle` executable found in `PATH` may belong to another Ruby installation, which aborts
  # with a version mismatch error when `RUBYLIB` points at the standard library of the running Ruby.
  # That is what happens in ruby/ruby CI, where the tests run with a freshly built `ruby`.
  #
  BUNDLE_COMMAND = [RbConfig.ruby, "-S", "bundle"]

  # Run `rbs collection` with fresh bundler environment
  #
  # You need this method to test `rbs collection` features.
  # `rbs collection` loads gems from Bundler context, so re-using the current Bundler context (used to develop rbs gem) causes issues.
  #
  # - If `bundler: true` is given, it runs `rbs collection` command with `bundle exec`
  # - If `bundler: false` is given, it runs `rbs collection` command without `bundle exec`
  #
  def run_rbs_collection(*commands, bundler:)
    stdout, stderr, status =
      Bundler.with_unbundled_env do
        bundle_exec = []
        bundle_exec = [*BUNDLE_COMMAND, "exec"] if bundler

        rbs_path = Pathname("#{__dir__}/../../lib").cleanpath.to_s
        if rblib = ENV["RUBYLIB"]
          rbs_path << (":" + rblib)
        end

        Open3.capture3({ "RUBYLIB" => rbs_path }, *bundle_exec, RbConfig.ruby, "#{__dir__}/../../exe/rbs", "--log-level=debug", "collection", *commands, chdir: Dir.pwd)
      end

    if block_given?
      yield status
    else
      assert_predicate status, :success?, stderr
    end

    [stdout, stderr]
  end

  def bundle_install(*gems)
    stdout, stderr, status =
      Bundler.with_unbundled_env do
        gems << 'prism' unless gems.include?('prism')

        gems = gems.map do |gem|
          if gem == :gemspec
            "gemspec"
          else
            if gem.is_a?(Array)
              "gem #{gem.map(&:inspect).join(", ")}"
            else
              "gem '#{gem}'"
            end
          end
        end

        (Pathname(Dir.pwd) + "Gemfile").write(<<~RUBY)
          source "https://rubygems.org"

          #{gems.join("\n")}
        RUBY

        Open3.capture3(*BUNDLE_COMMAND, "install", chdir: Dir.pwd)
      end

    assert_predicate status, :success?, stderr

    [stdout, stderr]
  end

  def with_cli
    orig_logger_output = RBS.logger_output
    RBS.logger_output = stdout
    yield CLI.new(stdout: stdout, stderr: stderr)
  ensure
    RBS.logger_output = orig_logger_output
    @stdout = nil
    @stderr = nil
  end

  def test_ast
    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(ast))
      end

      # Outputs a JSON
      JSON.parse stdout.string
    end
  end

  def test_no_stdlib_option
    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(--no-stdlib ast))
      end

      assert_equal '[]', stdout.string
    end
  end

  def test_list
    with_cli do |cli|
      assert_cli_success { cli.run(%w(-r logger list)) }
      assert_match %r{^::Logger \(class\)$}, stdout.string
      assert_match %r{^::Kernel \(module\)$}, stdout.string
      assert_match %r{^::_Each \(interface\)$}, stdout.string
    end

    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(-r logger list --class))
      end
      assert_match %r{^::Logger \(class\)$}, stdout.string
      refute_match %r{^::Kernel \(module\)$}, stdout.string
      refute_match %r{^::_Each \(interface\)$}, stdout.string
    end

    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(-r logger list --module))
      end
      refute_match %r{^::Logger \(class\)$}, stdout.string
      assert_match %r{^::Kernel \(module\)$}, stdout.string
      refute_match %r{^::_Each \(interface\)$}, stdout.string
    end

    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(-r logger list --interface))
      end
      refute_match %r{^::Logger \(class\)$}, stdout.string
      refute_match %r{^::Kernel \(module\)$}, stdout.string
      assert_match %r{^::_Each \(interface\)$}, stdout.string
    end

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)
      dir.join('alias.rbs').write(<<~RBS)
        class Foo = String

        module Bar = Kernel
      RBS

      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success do
            cli.run(%w(-I. list))
          end

          assert_match %r{^::Foo \(class alias\)$}, stdout.string
          assert_match %r{^::Bar \(module alias\)$}, stdout.string
        end
      end
    end
  end

  def test_ancestors
    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(ancestors ::Set))
      end
      assert_equal <<-EOF, stdout.string
::Set[A]
::Enumerable[A]
::Object
::Kernel
::BasicObject
      EOF
    end

    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(ancestors --instance ::Set))
      end
      assert_equal <<-EOF, stdout.string
::Set[A]
::Enumerable[A]
::Object
::Kernel
::BasicObject
      EOF
    end

    with_cli do |cli|
      assert_cli_success do
        cli.run(%w(ancestors --singleton ::Set))
      end

      assert_equal <<-EOF, stdout.string
singleton(::Set)
singleton(::Object)
singleton(::BasicObject)
::Class
::Module
::Object
::Kernel
::BasicObject
      EOF
    end

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)
      dir.join('alias.rbs').write(<<~RBS)
        class Foo = String

        class Bar
        end
      RBS

      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success do
            cli.run(%w(-I. ancestors ::Foo))
          end

          assert_equal <<~EOF, stdout.string
            ::String
            ::Comparable
            ::Object
            ::Kernel
            ::BasicObject
          EOF
        end
      end
    end
  end

  def test_methods
    with_cli do |cli|
      assert_cli_success { cli.run(%w(methods ::Set)) }
      assert_cli_success { cli.run(%w(methods --instance ::Set)) }
      assert_cli_success { cli.run(%w(methods --singleton ::Set)) }
    end

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)
      dir.join('alias.rbs').write(<<~RBS)
        class Foo = String

        module Bar = Kernel
      RBS

      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success do
            cli.run(%w(-I. methods ::Foo))
          end
          assert_match %r{^puts \(private\)$}, stdout.string
        end

        with_cli do |cli|
          assert_cli_success do
            cli.run(%w(-I. methods --singleton ::Bar))
          end
          assert_match %r{^puts \(public\)$}, stdout.string
        end
      end
    end
  end

  def test_method
    with_cli do |cli|
      assert_cli_success { cli.run(%w(method ::Object yield_self)) }
      assert_includes stdout.string, '::Object#yield_self'
      assert_includes stdout.string, 'defined_in: ::Kernel'
      assert_includes stdout.string, 'implementation: ::Kernel'
      assert_includes stdout.string, 'accessibility: public'
      assert_includes stdout.string, 'types:'
      assert_includes stdout.string, '  () -> ::Enumerator[self, untyped]'
      assert_includes stdout.string, 'core/kernel.rbs'
      assert_includes stdout.string, '| [T] () { (self) -> T } -> T'
      assert_includes stdout.string, 'core/kernel.rbs'
    end

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)
      dir.join('alias.rbs').write(<<~RBS)
        class Foo = String

        module Bar = Kernel
      RBS

      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success { cli.run(%w(-I. method ::Foo puts)) }
          assert_match %r{^::Foo#puts$}, stdout.string
        end

        with_cli do |cli|
          assert_cli_success { cli.run(%w(-I. method --singleton ::Bar puts)) }
          assert_match %r{^::Bar\.puts$}, stdout.string
        end
      end
    end

  end

  def test_missing_class
    with_cli do |cli|
      refute_cli_success { cli.run(%w(ancestors ::NoSuchClass)) }
      assert_equal "Cannot find class: ::NoSuchClass\n", stdout.string
    end

    with_cli do |cli|
      refute_cli_success { cli.run(%w(methods ::NoSuchClass)) }
      assert_equal "Cannot find class: ::NoSuchClass\n", stdout.string
    end

    with_cli do |cli|
      refute_cli_success { cli.run(%w(method ::NoSuchClass foo)) }
      assert_equal "Cannot find class: ::NoSuchClass\n", stdout.string
    end
  end

  def test_validate
    with_cli do |cli|
      assert_cli_success cli.run(%w(--log-level=info validate))
      assert_match(/Validating/, stdout.string)
    end

    with_cli do |cli|
      assert_cli_success cli.run(%w(--log-level=warn validate --silent))
      assert_match(/`--silent` option is deprecated because it's silent by default\. You can use --log-level option of rbs command to display more information\.$/, stdout.string)
    end
  end

  def test_validate_no_type_found_error_1
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        class Hello::World
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:1:0...2:3: Could not find ::Hello (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_no_type_found_error_2
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        Hello::World: Integer
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:1:0...1:21: Could not find ::Hello (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_no_type_found_error_3
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        type Hello::t = Integer
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:1:0...1:23: Could not find ::Hello (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_no_type_found_error_4
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        class Foo[A]
          extend Bar[A]
        end

        module Bar[B]
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:2:13...2:14: Could not find A (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_module_singleton_self_type
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        class Box[T]
        end

        module Container[T]
        end

        module ClassMethods : singleton(Box), singleton(Container)
        end
        RBS

        assert_cli_success do
          cli.run(["-I", dir, "validate"])
        end
      end
    end
  end

  def test_validate_with_cyclic_type_parameter_bound_1
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        class Foo[A < _Each[B], B < _Foo[A]]
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:1:9...1:36: Cyclic type parameter bound is prohibited (RBS::CyclicTypeParameterBound)"
      end
    end
  end

  def test_validate_with_cyclic_type_parameter_bound_2
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          class Foo[A < _Each[B]]
            def foo: [X < _Foo[Y]] () -> X

            def bar: [X < _Foo[Y], Y < _Bar[Z], Z < _Baz[X]] () -> void
          end

          class B
          end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:4:11...4:50: Cyclic type parameter bound is prohibited (RBS::CyclicTypeParameterBound)"
      end
    end
  end

  def test_validate_with_cyclic_type_parameter_bound_3
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        interface _Foo[A < _Each[B], B < _Baz[A]]
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:1:14...1:41: Cyclic type parameter bound is prohibited (RBS::CyclicTypeParameterBound)"
      end
    end
  end

  def test_validate_with_cyclic_type_parameter_bound_4
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        interface _Foo[A]
          def foo: [X < _Foo[Y]] () -> X

          def bar: [X < _Foo[Y], Y < _Bar[Z], Z < _Baz[X]] () -> void
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "a.rbs:4:11...4:50: Cyclic type parameter bound is prohibited (RBS::CyclicTypeParameterBound)"
      end
    end
  end

  def test_validate_method_type_parameter_bound
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          class Foo
            def a: [T < Nope] (T) -> void
            def b: [T > Nope] (T) -> void
            def c: () -> void
                 | [T < Array[Integer, String]] (T) -> void
            def self.d: [T < Array[Nope]] (T) -> void
          end

          interface _Foo
            def a: [T < _Nope] (T) -> void
            def b: [T < Array[Integer, String]] (T) -> void
          end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "--log-level=warn", "validate"])
        end

        assert_include stdout.string, "a.rbs:2:14...2:18: Could not find Nope (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:3:14...3:18: Could not find Nope (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:5:14...5:36: ::Array expects parameters [unchecked out E], but given args [::Integer, ::String] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "a.rbs:6:25...6:29: Could not find Nope (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:10:14...10:19: Could not find _Nope (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:11:14...11:36: ::Array expects parameters [unchecked out E], but given args [::Integer, ::String] (RBS::InvalidTypeApplicationError)"
      end
    end
  end

  def test_validate_method_type_parameter_bound_success
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          class Foo[A]
            class Bar
            end

            def a: [T < Bar, S < Array[T]] (T, S) -> void
            def b: [T > Integer] (T) -> void
            def c: [T < Array[A]] (T) -> void
          end
        RBS

        assert_cli_success do
          cli.run(["-I", dir, "validate"])
        end
      end
    end
  end

  def test_validate__generics_default
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          module A[T = Integer]
          end

          class B[S = String]
          end

          interface _C[T = Symbol]
          end

          class Foo[T = A]
            type t = A

            def foo: () -> A

            def self.bar: () -> B
          end

          class Bar < B
            include A
            extend A
            include _C
            extend _C
          end

          module Baz : A, _C
          end
        RBS

        assert_cli_success do
          cli.run(["-I", dir, "validate"])
        end
      end
    end
  end

  def test_validate__generics_default2
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        dir = Pathname(dir)

        (dir + 'a.rbs').write(<<~RBS)
          module A[T = Integer]
          end

          class B[S = String]
          end

          interface _C[T = Symbol]
          end
        RBS

        (dir + "x0.rbs").write(<<~RBS)
          class X0[T = A[Symbol, Symbol]]
          end
        RBS

        (dir + "x1.rbs").write(<<~RBS)
          class X1 < B[String, untyped]
          end
        RBS

        (dir + "x2.rbs").write(<<~RBS)
          class X2
            include A[String, untyped]
          end
        RBS

        (dir + "x3.rbs").write(<<~RBS)
          class X3
            include _C[String, untyped]
          end
        RBS

        (dir + "x4.rbs").write(<<~RBS)
          class X4
            prepend A[String, untyped]
          end
        RBS

        (dir + "x5.rbs").write(<<~RBS)
          class X5
            extend A[String, untyped]
          end
        RBS

        (dir + "x6.rbs").write(<<~RBS)
          class X6
            extend _C[String, untyped]
          end
        RBS

        (dir + "x7.rbs").write(<<~RBS)
          module X7 : A[String, untyped]
          end
        RBS

        refute_cli_success do
          cli.run(["-I", dir.to_s, "validate"])
        end

        assert_include stdout.string, "/x0.rbs:1:13...1:30: ::A expects parameters [T = ::Integer], but given args [::Symbol, ::Symbol] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "/x1.rbs:1:11...1:29: ::B expects parameters [S = ::String], but given args [::String, untyped] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "/x2.rbs:2:2...2:28: ::A expects parameters [T = ::Integer], but given args [::String, untyped] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "/x3.rbs:2:2...2:29: ::_C expects parameters [T = ::Symbol], but given args [::String, untyped] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "/x4.rbs:2:2...2:28: ::A expects parameters [T = ::Integer], but given args [::String, untyped] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "/x5.rbs:2:2...2:27: ::A expects parameters [T = ::Integer], but given args [::String, untyped] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "/x6.rbs:2:2...2:28: ::_C expects parameters [T = ::Symbol], but given args [::String, untyped] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "/x7.rbs:1:12...1:30: ::A expects parameters [T = ::Integer], but given args [::String, untyped] (RBS::InvalidTypeApplicationError)"
      end
    end
  end

  def test_validate__generics_default_ref
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          module A[A, B = A, C = B?]
          end

          class B[A, B = A, C = B?]
          end

          interface _C[A, B = A, C = B?]
          end

          type t[A, B = A, C = B?] = untyped
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end

        assert_include stdout.string, "/a.rbs:1:23...1:25: the default of C cannot include optional type parameter (RBS::TypeParamDefaultReferenceError)\n"
        assert_include stdout.string, "/a.rbs:4:22...4:24: the default of C cannot include optional type parameter (RBS::TypeParamDefaultReferenceError)\n"
        assert_include stdout.string, "/a.rbs:7:27...7:29: the default of C cannot include optional type parameter (RBS::TypeParamDefaultReferenceError)\n"
        assert_include stdout.string, "/a.rbs:10:21...10:23: the default of C cannot include optional type parameter (RBS::TypeParamDefaultReferenceError)\n"
      end
    end
  end

  def test_validate_multiple
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          class Foo
            def foo: () -> Nothing
          end

          class Bar
            def bar: () -> Nothing
          end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "--log-level=warn", "validate"])
        end

        assert_include stdout.string, "a.rbs:2:17...2:24: Could not find Nothing (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:6:17...6:24: Could not find Nothing (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_unresolved_type_name_with_same_name_at_top_level
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        # `Foo` in `Outer::Test` is `::Outer::Foo`, which has no `Bar`, `_Baz`, and `baz`
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          module Outer
            class Foo
            end

            class Test
              def a: () -> Foo::Bar
              def b: () -> singleton(Foo::Bar)
              def c: () -> Foo::_Baz
              def d: () -> Foo::baz
            end
          end
        RBS

        # `::Foo` has them, but it is not the `Foo` that `Outer::Test` refers to
        (Pathname(dir) + 'b.rbs').write(<<~RBS)
          class Foo
            class Bar
            end

            interface _Baz
            end

            type baz = Integer
          end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "--log-level=warn", "validate"])
        end

        assert_include stdout.string, "a.rbs:6:17...6:25: Could not find Foo::Bar (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:7:17...7:36: Could not find Foo::Bar (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:8:17...8:26: Could not find Foo::_Baz (RBS::NoTypeFoundError)"
        assert_include stdout.string, "a.rbs:9:17...9:25: Could not find Foo::baz (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_multiple_with_fail_fast
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          class Foo
            def foo: () -> Nothing
          end
          class Bar
            def bar: () -> Nothing
          end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "--log-level=warn", "validate", "--fail-fast"])
        end
        assert_include stdout.string, "a.rbs:2:17...2:24: Could not find Nothing (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_multiple_with_many_errors
    with_cli do |cli|
      refute_cli_success do
        cli.run(%w(--log-level=warn -I test/multiple_error.rbs validate))
      end
      assert_include(stdout.string, "test/multiple_error.rbs:6:17...6:24: ::TypeArg expects parameters [T], but given args [] (RBS::InvalidTypeApplicationError)")
      assert_include(stdout.string, "test/multiple_error.rbs:8:0...9:3: Detected recursive ancestors: ::RecursiveAncestor < ::RecursiveAncestor (RBS::RecursiveAncestorError)")
      assert_include(stdout.string, "test/multiple_error.rbs:11:15...11:22: Could not find Nothing (RBS::NoTypeFoundError)")
      assert_include(stdout.string, "test/multiple_error.rbs:13:0...14:3: Could not find super class: Nothing (RBS::NoSuperclassFoundError)")
      assert_include(stdout.string, "test/multiple_error.rbs:15:22...15:28: Cannot inherit a module: ::Kernel (RBS::InheritModuleError)")
      assert_include(stdout.string, "test/multiple_error.rbs:17:25...17:32: Could not find self type: Nothing (RBS::NoSelfTypeFoundError)")
      assert_include(stdout.string, "test/multiple_error.rbs:20:2...20:17: Could not find mixin: Nothing (RBS::NoMixinFoundError)")
      assert_include(stdout.string, "test/multiple_error.rbs:23:2...23:19: ::DuplicatedMethodDefinition#a has duplicated definitions in test/multiple_error.rbs:24:2...24:19 (RBS::DuplicatedMethodDefinitionError)")
      assert_include(stdout.string, "test/multiple_error.rbs:34:2...34:48: Duplicated method definition: ::DuplicatedInterfaceMethodDefinition_3#a (RBS::DuplicatedInterfaceMethodDefinitionError)")
      assert_include(stdout.string, "test/multiple_error.rbs:37:2...37:17: Unknown method alias name: nothing => a (::UnknownMethodAlias) (RBS::UnknownMethodAliasError)")
      assert_include(stdout.string, "test/multiple_error.rbs:43:0...44:3: Superclass mismatch: ::SuperclassMismatch (RBS::SuperclassMismatchError)")
      assert_include(stdout.string, "test/multiple_error.rbs:52:0...53:3: Generic parameters mismatch: ::GenericParameterMismatch (RBS::GenericParameterMismatchError)")
      assert_include(stdout.string, "test/multiple_error.rbs:58:9...58:20: Type parameter variance error: T is covariant but used as incompatible variance (RBS::InvalidVarianceAnnotationError)")
      assert_include(stdout.string, "test/multiple_error.rbs:61:2...61:11: Unknown method alias name: a => a (::RecursiveAliasDefinition) (RBS::UnknownMethodAliasError)")
      assert_include(stdout.string, "test/multiple_error.rbs:66:2...66:25: Cannot include a class `::MixinClassClass` in the definition of `::MixinClassModule` (RBS::MixinClassError)")
      assert_include(stdout.string, "test/multiple_error.rbs:77:37...77:44: Could not find Nothing (RBS::NoTypeFoundError)")
      assert_include(stdout.string, "test/multiple_error.rbs:78:35...78:61: A ::CyclicClassAliasDefinition is a cyclic definition (RBS::CyclicClassAliasDefinitionError)")
      assert_include(stdout.string, "test/multiple_error.rbs:48:2...48:27: Invalid method overloading: ::_InvalidOverloadMethod#foo (RBS::InvalidOverloadMethodError)")
      assert_include(stdout.string, "test/multiple_error.rbs:75:11...75:50: Cyclic type parameter bound is prohibited (RBS::CyclicTypeParameterBound)")
      assert_include(stdout.string, "test/multiple_error.rbs:69:2...69:12: Recursive type alias definition found for: a (RBS::RecursiveTypeAliasError)")
      assert_include(stdout.string, "test/multiple_error.rbs:72:2...72:25: Nonregular generic type alias is prohibited: ::NonregularTypeAlias::bar, ::NonregularTypeAlias::bar[T?] (RBS::NonregularTypeAliasError)")
    end
  end

  def test_validate_multiple_fail_fast
    with_cli do |cli|
      refute_cli_success do
        cli.run(%w(--log-level=warn -I test/multiple_error.rbs validate --fail-fast))
      end
      assert_include(stdout.string, "test/multiple_error.rbs:6:17...6:24: ::TypeArg expects parameters [T], but given args []")
    end
  end

  def test_validate_878
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        class Bar[out X]
          def voice: [X] { () -> X } -> String
        end
        RBS

        assert_cli_success cli.run(["-I", dir, "validate"])
      end
    end
  end

  def test_undefined_interface
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        class Foo
          def void: () -> _Void
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end
        assert_match %r{a.rbs:2:18...2:23: Could not find _Void \(.*RBS::NoTypeFoundError.*\)}, stdout.string
      end
    end
  end

  def test_undefined_alias
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        class Foo
          def void: () -> voida
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end
        assert_match %r{a.rbs:2:18...2:23: Could not find voida \(.*RBS::NoTypeFoundError.*\)}, stdout.string
      end
    end
  end

  def test_undefined_absolute_name_in_context
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
        module Foo
          interface _Bar
          end

          type baz = Integer

          def bar: () -> ::_Bar

          def baz: () -> ::baz
        end
        RBS

        refute_cli_success do
          cli.run(["-I", dir, "validate"])
        end
        assert_match %r{a.rbs:7:17...7:23: Could not find ::_Bar \(.*RBS::NoTypeFoundError.*\)}, stdout.string
        assert_match %r{a.rbs:9:17...9:22: Could not find ::baz \(.*RBS::NoTypeFoundError.*\)}, stdout.string
      end
    end
  end

  def test_constant
    with_cli do |cli|
      assert_cli_success cli.run(%w(constant Pathname))
      assert_cli_success cli.run(%w(constant --context File IO))
    end
  end

  def test_version
    with_cli do |cli|
      assert_cli_success cli.run(%w(version))
    end
  end

  def test_validate_inline
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rbs').write(<<~RBS)
          class Foo
          end
        RBS
        (Pathname(dir) + 'lib').mkdir
        (Pathname(dir) + 'lib/bar.rb').write(<<~RUBY)
          class Bar < Foo
            # @rbs (Integer) -> Foo
            def bar(x) = Foo.new
          end
        RUBY

        assert_cli_success do
          cli.run(["-I", dir, "--inline", "#{dir}/lib", "validate"])
        end
      end
    end
  end

  def test_validate_inline_error
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rb').write(<<~RUBY)
          class Foo
            # @rbs (Integer) -> Nothing
            def foo(x) = nil
          end

          class Bar
            include Enumerable
          end
        RUBY

        refute_cli_success do
          cli.run(["--inline", dir, "validate"])
        end

        assert_include stdout.string, "a.rb:2:22...2:29: Could not find Nothing (RBS::NoTypeFoundError)"
        assert_include stdout.string, "  # @rbs (Integer) -> Nothing\n"
        assert_include stdout.string, "a.rb:7:2...7:20: ::Enumerable expects parameters [unchecked out E], but given args [] (RBS::InvalidTypeApplicationError)"
      end
    end
  end

  def test_validate_inline_method_type_parameter_bound
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rb').write(<<~RUBY)
          class Foo
            # @rbs [T < Nope] (T) -> void
            def foo(x) = nil
          end
        RUBY

        refute_cli_success do
          cli.run(["--inline", dir, "validate"])
        end

        assert_include stdout.string, "a.rb:2:14...2:18: Could not find Nope (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_inline_super_class_and_alias
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rb').write(<<~RUBY)
          class StringArray < Array #[Array[String, Integer]]
          end

          Missing = Nope #: class-alias Nope
        RUBY

        refute_cli_success do
          cli.run(["--inline", dir, "validate"])
        end

        assert_include stdout.string, "a.rb:1:28...1:50: ::Array expects parameters [unchecked out E], but given args [::String, ::Integer] (RBS::InvalidTypeApplicationError)"
        assert_include stdout.string, "a.rb:4:0...4:14: Could not find Nope (RBS::NoTypeFoundError)"
      end
    end
  end

  def test_validate_inline_diagnostics
    with_cli do |cli|
      Dir.mktmpdir do |dir|
        (Pathname(dir) + 'a.rb').write(<<~RUBY)
          class Foo < Struct.new(:x)
          end

          def toplevel = nil

          def broken = (1
        RUBY

        assert_cli_success do
          cli.run(["--inline", dir, "validate"])
        end

        assert_include stdout.string, "a.rb:1:12...1:26: Super class name must be a constant (RBS::InlineParser::Diagnostic::NonConstantSuperClassName)"
        assert_include stdout.string, "a.rb:4:4...4:12: Top-level method definition is not supported (RBS::InlineParser::Diagnostic::TopLevelMethodDefinition)"
        assert_include stdout.string, "a.rb:7:0: Ruby syntax error: expected a matching `)`"
      end
    end
  end

  def test_paths
    with_cli do |cli|
      assert_cli_success cli.run(%w(-r logger -I no-such-dir paths))
      assert_match %r{/core \(dir, core\)$}, stdout.string
      assert_match %r{/stdlib/logger/0 \(dir, library, name=logger\)$}, stdout.string
      assert_match %r{^no-such-dir \(absent\)$}, stdout.string
    end
  end

  def test_paths_inline
    with_cli do |cli|
      assert_cli_success cli.run(%w(-I sig --inline lib --inline no-such-dir paths))
      assert_match %r{^sig \(dir\)$}, stdout.string
      assert_match %r{^lib \(dir, inline\)$}, stdout.string
      assert_match %r{^no-such-dir \(absent, inline\)$}, stdout.string
    end
  end

  def test_paths_with_gem
    omit unless has_gem?("rbs-amber")

    with_cli do |cli|
      assert_cli_success cli.run(%w(-r rbs-amber paths))
      assert_match %r{/core \(dir, core\)$}, stdout.string
      assert_match %r{/sig \(dir, library, name=rbs-amber\)$}, stdout.string
    end
  end

  def test_vendor
    Dir.mktmpdir do |d|
      Dir.chdir(d) do
        with_cli do |cli|
          assert_cli_success cli.run(%w(vendor --vendor-dir=dir1))

          assert_predicate Pathname(d) + "dir1/core", :directory?
        end
      end
    end
  end

  def test_vendor_gem
    omit unless has_gem?("rbs-amber")

    Dir.mktmpdir do |d|
      Dir.chdir(d) do
        with_cli do |cli|
          assert_cli_success cli.run(%w(-r rbs-amber vendor --vendor-dir=dir1))

          assert_predicate Pathname(d) + "dir1/rbs-amber-1.0.0", :directory?
        end
      end
    end
  end

  def test_parse
    Dir.mktmpdir do |dir|
      dir = Pathname(dir)
      dir.join('syntax_error.rbs').write(<<~RBS)
        class C
          def foo: () ->
        end
      RBS
      dir.join('semantics_error.rbs').write(<<~RBS)
        interface _I
          def self.foo: () -> void
        end
      RBS
      dir.join('no_error.rbs').write(<<~RBS)
        class C
          def foo: () -> void
        end
      RBS

      with_cli do |cli|
        refute_cli_success { cli.run(%W(parse #{dir})) }

        assert_equal [
          "#{dir}/semantics_error.rbs:2:10...2:11: Syntax error: expected a token `pCOLON`, token=`.` (pDOT) (RBS::ParsingError)",
          "",
          "    def self.foo: () -> void",
          "            ^",
          "#{dir}/syntax_error.rbs:3:0...3:3: Syntax error: unexpected token for simple type, token=`end` (kEND) (RBS::ParsingError)",
          "",
          "  end",
          "  ^^^"
        ], stdout.string.gsub(/\e\[.*?m/, '').split("\n")
      end
    end
  end

  def test_parse_e
    with_cli do |cli|
      assert_cli_success cli.run(['parse', '-e', 'class C end'])
      assert_empty stdout.string

      refute_cli_success { cli.run(['parse', '-e', 'class C en']) }
      assert_equal [
        "-e:1:8...1:10: Syntax error: unexpected token for class/module declaration member, token=`en` (tLIDENT) (RBS::ParsingError)",
        "",
        "  class C en",
        "          ^^"
      ], stdout.string.gsub(/\e\[.*?m/, '').split("\n")
    end
  end

  def test_parse_type
    with_cli do |cli|
      assert_cli_success cli.run(['parse', '--type', '-e', 'bool'])
      assert_empty stdout.string

      refute_cli_success { cli.run(['parse', '--type', '-e', '?']) }
      assert_equal [
        "-e:1:0...1:1: Syntax error: unexpected token for simple type, token=`?` (pQUESTION) (RBS::ParsingError)",
        "",
        "  ?",
        "  ^"
      ], stdout.string.gsub(/\e\[.*?m/, '').split("\n")
    end
  end

  def test_parse_method_type
    with_cli do |cli|
      assert_cli_success cli.run(['parse', '--method-type', '-e', '() -> void'])
      assert_empty stdout.string

      refute_cli_success cli.run(['parse', '--method-type', '-e', '()'])
      assert_equal [
        "-e:1:2...1:2: Syntax error: expected a token `pARROW`, token=`` (pEOF) (RBS::ParsingError)",
        "",
        "  ()",
        "    ^"
      ], stdout.string.gsub(/\e\[.*?m/, '').split("\n")
    end
  end

  def test_prototype_no_parser
    omit_on_truffle_ruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on TruffleRuby"
    omit_on_jruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on JRuby"

    Dir.mktmpdir do |dir|
      with_cli do |cli|
        def cli.has_parser?
          false
        end

        refute_cli_success cli.run(%w(prototype rb))
        refute_cli_success cli.run(%w(prototype rbi))

        assert_equal "Not supported on this interpreter (ruby).\n", stdout.string.lines[0]
        assert_equal "Not supported on this interpreter (ruby).\n", stdout.string.lines[1]
      end
    end
  end

  def test_prototype_batch
    omit_on_truffle_ruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on TruffleRuby"
    omit_on_jruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on JRuby"

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      (dir + "lib").mkdir
      (dir + "lib/a.rb").write(<<-RUBY)
module A
end
      RUBY
      (dir + "lib/a").mkdir
      (dir + "lib/a/b.rb").write(<<-RUBY)
module A
  class B
  end
end
      RUBY
      (dir + "lib/c.rb").write(<<-RUBY)
module C
end
      RUBY
      (dir + "Gemfile").write(<<-RUBY)
source "https://rubygems.org"

gem "rbs"
      RUBY

      (dir+"sig").mkdir
      (dir + "sig/c.rbs").write(<<-RUBY)
module C
end
      RUBY

      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success cli.run(%w(prototype rb --out_dir=sig lib Gemfile))

          assert_equal <<-EOM, cli.stdout.string
Processing `lib`...
  Generating RBS for `lib/a/b.rb`...
    - Writing RBS to `sig/a/b.rbs`...
  Generating RBS for `lib/a.rb`...
    - Writing RBS to `sig/a.rbs`...
  Generating RBS for `lib/c.rb`...
    - Skipping existing file `sig/c.rbs`...
Processing `Gemfile`...
  Generating RBS for `Gemfile`...
    - Writing RBS to `sig/Gemfile.rbs`...

>>>> Skipped existing 1 files. Use `--force` option to update the files.
  bundle exec rbs prototype rb --out_dir\\=sig --force lib/c.rb
        EOM
        end
      end

      assert_predicate dir + "sig", :directory?
      assert_predicate dir + "sig/a.rbs", :exist?
      assert_predicate dir + "sig/a", :exist?
      assert_predicate dir + "sig/a/b.rbs", :exist?
    end
  end

  def test_prototype_batch_outer
    omit_on_truffle_ruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on TruffleRuby"
    omit_on_jruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on JRuby"

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      (dir + "test").mkdir
      (dir + "test/a_test.rb").write(<<-RUBY)
module A
end
      RUBY

      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success cli.run(%w(prototype rb --out_dir=sig --base_dir=lib test/a_test.rb))

          assert_equal <<-EOM, cli.stdout.string
Processing `test/a_test.rb`...
  Generating RBS for `test/a_test.rb`...
  ⚠️  Cannot write the RBS to outside of the output dir: `../test/a_test.rb`
          EOM
        end
      end

      refute_predicate dir + "sig", :directory?
    end
  end

  def test_prototype_batch_syntax_error
    omit_on_truffle_ruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on TruffleRuby"
    omit_on_jruby! "`rbs prototype` requires `RubyVM::AbstractSyntaxTree`, which is not available on JRuby"

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      (dir + "lib").mkdir
      (dir + "lib/a.rb").write(<<-RUBY)
class A < {{SUPER_CLASS}}
end
      RUBY

      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success cli.run(%w(prototype rb --out_dir=sig lib))

          assert_equal <<-EOM, cli.stdout.string
Processing `lib`...
  Generating RBS for `lib/a.rb`...
  ⚠️  Unable to parse due to SyntaxError: `lib/a.rb`
          EOM
        end
      end

      refute_predicate dir + "sig", :directory?
    end
  end

  def test_prototype__runtime__todo
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        with_cli do |cli|
          begin
            old = $stderr
            $stderr = cli.stderr
            assert_cli_success cli.run(%w(prototype runtime --todo ::Object))
          ensure
            $stderr = old
          end

          assert_equal <<~EOM, cli.stdout.string
          EOM

          assert_match Regexp.new(Regexp.escape "Generating prototypes with `--todo` option is experimental"), cli.stderr.string
        end
      end
    end
  end


  def test_test
    omit_on_truffle_ruby! "`rbs test` relies on `TracePoint` `:end` event, which is not supported on TruffleRuby"
    omit_on_jruby! "`rbs test` relies on `TracePoint` `:end` event, which is not supported on JRuby"

    Dir.mktmpdir do |dir|
      dir = Pathname(dir)
      dir.join('foo.rbs').write(<<~RBS)
        class Foo
          def foo: () -> void
        end

        module Bar
          class Baz
            def foo: () -> void
          end
        end
      RBS

      with_cli do |cli|
        # `exit` is a common shell built-in command.
        assert_rbs_test_no_errors(cli, dir, %w(--target ::Foo exit))

        refute_cli_success cli.run(%w(test))
        refute_cli_success cli.run(%W(-I #{dir} test))
        refute_cli_success cli.run(%W(-I #{dir} test --target ::Foo))
      end
    end
  end

  def with_collection_file(path)
    previous = ENV["RBS_COLLECTION_FILE"]
    ENV["RBS_COLLECTION_FILE"] = path
    yield
  ensure
    ENV["RBS_COLLECTION_FILE"] = previous
  end

  def test_collection_file_env_discovery
    Dir.mktmpdir do |dir|
      dir = Pathname(dir).realpath
      default = dir + RBS::Collection::Config::PATH
      default.write("")
      (dir + "nested").mkpath

      Dir.chdir(dir + "nested") do
        with_collection_file(nil) do
          assert_equal default, RBS::Collection::Config.find_config_path
        end

        with_collection_file("") do
          assert_equal default, RBS::Collection::Config.find_config_path
        end

        with_collection_file("../alternate.yaml") do
          assert_equal dir + "alternate.yaml", RBS::Collection::Config.find_config_path
        end

        with_collection_file((dir + "absolute.yaml").to_s) do
          assert_equal dir + "absolute.yaml", RBS::Collection::Config.find_config_path
        end
      end
    end
  end

  def test_collection_init_env_and_cli_precedence
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        with_collection_file("alternate.yaml") do
          with_cli do |cli|
            assert_cli_success cli.run(%w(collection init))
            assert_predicate Pathname("alternate.yaml"), :file?
            refute_predicate RBS::Collection::Config::PATH, :exist?
          end

          with_cli do |cli|
            assert_cli_success cli.run(%w(--collection explicit.yaml collection init))
            assert_predicate Pathname("explicit.yaml"), :file?
          end
        end
      end
    end
  end

  def test_collection_missing_env_file_does_not_fall_back
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        RBS::Collection::Config::PATH.write("sources: []\npath: .gem_rbs_collection\n")

        with_collection_file("missing.yaml") do
          with_cli do |cli|
            refute_cli_success cli.run(%w(collection install --frozen))
            assert_match(/missing\.lock\.yaml not found/, stderr.string)
          end
        end
      end
    end
  end

  def test_collection_env_uses_matching_lockfile_and_loads_signatures
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        Pathname("config/local/example/1.0").mkpath
        Pathname("config/local/example/1.0/example.rbs").write("class CollectionEnvExample end")
        Pathname("config/alternate.lock.yaml").write(<<~YAML)
          path: installed
          gems:
          - name: example
            version: "1.0"
            source:
              type: local
              path: local
        YAML

        with_collection_file("config/alternate.yaml") do
          with_cli do |cli|
            assert_cli_success cli.run(%w(collection install --frozen))
            assert_predicate Pathname("config/installed/example/1.0"), :symlink?
          end

          with_cli do |cli|
            assert_cli_success cli.run(%w(list --class))
            assert_match(/^::CollectionEnvExample \(class\)$/, stdout.string)
          end

          with_cli do |cli|
            assert_cli_success cli.run(%w(--no-collection list --class))
            refute_match(/^::CollectionEnvExample \(class\)$/, stdout.string)
          end
        end
      end
    end
  end

  def test_collection_init
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        with_cli do |cli|
          assert_cli_success do
            cli.run(%w(collection init))
          end

          config = Pathname(dir).join(RBS::Collection::Config::PATH).read
          assert_match(/gems in your Gemfile\.lock/, config)
          assert_match(/rbs collection install/, config)

          yaml = YAML.load(config)
          assert_equal ".gem_rbs_collection", yaml["path"]
          assert_equal ["ruby/gem_rbs_collection"], yaml["sources"].map {|source| source["name"] }

          assert_match(/created: .*rbs_collection\.yaml/, stdout.string)
          assert_match(/gems in your Gemfile\.lock/, stdout.string)
          assert_match(/\$ rbs collection install/, stdout.string)
        end
      end
    end
  end

  def test_collection_install_without_config
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        with_cli do |cli|
          refute_cli_success do
            cli.run(%w(collection install))
          end

          assert_match(/rbs_collection\.yaml not found/, stderr.string)
          assert_match(/rbs collection init/, stderr.string)
        end
      end
    end
  end

  def test_collection_update_without_config
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        with_cli do |cli|
          refute_cli_success do
            cli.run(%w(collection update))
          end

          assert_match(/rbs_collection\.yaml not found/, stderr.string)
          assert_match(/rbs collection init/, stderr.string)
        end
      end
    end
  end

  def test_collection_install_without_gemfile
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        Pathname(dir).join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources: []
          path: .gem_rbs_collection
        YAML

        _stdout, stderr = run_rbs_collection("install", bundler: false) do |status|
          refute_predicate status, :success?
        end

        assert_match(/Gemfile not found/, stderr)
      end
    end
  end

  def test_collection_install_without_gemfile_lock
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)
        dir.join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources: []
          path: .gem_rbs_collection
        YAML
        dir.join("Gemfile").write(<<~RUBY)
          source "https://rubygems.org"
        RUBY

        _stdout, stderr = run_rbs_collection("install", bundler: false) do |status|
          refute_predicate status, :success?
        end

        assert_match(/Gemfile\.lock not found/, stderr)
        assert_match(/bundle install/, stderr)
      end
    end
  end

  def test_collection_install_frozen_without_lockfile
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        Pathname(dir).join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources: []
          path: .gem_rbs_collection
        YAML

        with_cli do |cli|
          refute_cli_success do
            cli.run(%w(collection install --frozen))
          end

          assert_match(/rbs_collection\.lock\.yaml not found/, stderr.string)
          assert_match(/without `--frozen`/, stderr.string)
        end
      end
    end
  end

  def test_collection_install_frozen_without_config_and_lockfile
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        with_cli do |cli|
          refute_cli_success do
            cli.run(%w(collection install --frozen))
          end

          assert_match(/rbs_collection\.lock\.yaml not found/, stderr.string)
          assert_match(/rbs collection init/, stderr.string)
        end
      end
    end
  end

  def test_collection_install
    omit_on_jruby! "`rbs collection install` runs `bundle install`, which builds native gem extensions that do not compile on JRuby"

    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)
        dir.join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}
        YAML

        bundle_install('ast', 'abbrev', 'bigdecimal', 'logger', 'tsort')
        _stdout, _stderr = run_rbs_collection("install", bundler: true)

        rbs_collection_lock = dir.join('rbs_collection.lock.yaml')
        assert rbs_collection_lock.exist?
        rbs_collection_lock.delete

        collection_dir = dir.join('gem_rbs_collection/ast')
        assert collection_dir.exist?
        collection_dir.rmtree

        Dir.mkdir("child")
        Dir.chdir("child") do
          _stdout, _stderr = run_rbs_collection("install", bundler: true)
          assert rbs_collection_lock.exist?
          assert collection_dir.exist?
        end
      end
    end
  end

  def test_collection_install_frozen
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)
        lock_content = <<~YAML
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems
          path: #{dir.join('gem_rbs_collection')}
          gems:
            - name: ast
              version: "2.4"
              source:
                name: ruby/gem_rbs_collection
                remote: https://github.com/ruby/gem_rbs_collection.git
                revision: b4d3b346d9657543099a35a1fd20347e75b8c523
                repo_dir: gems
        YAML
        dir.join('rbs_collection.lock.yaml').write(lock_content)

        run_rbs_collection("install", "--frozen", bundler: false)

        refute dir.join(RBS::Collection::Config::PATH).exist?
        assert dir.join('gem_rbs_collection/ast').exist?
        assert_equal lock_content, dir.join('rbs_collection.lock.yaml').read
      end
    end
  end

  def test_collection_update
    omit_on_jruby! "`rbs collection update` runs `bundle install`, which builds native gem extensions that do not compile on JRuby"

    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)
        dir.join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}
        YAML

        bundle_install('ast', 'abbrev', 'bigdecimal', 'logger', 'tsort')
        run_rbs_collection("update", bundler: true)

        assert dir.join('rbs_collection.lock.yaml').exist?
        assert dir.join('gem_rbs_collection/ast').exist?
      end
    end
  end

  def test_collection_install_gemspec
    omit_on_jruby! "`rbs collection install` runs `bundle install`, which builds native gem extensions that do not compile on JRuby"

    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)
        dir.join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}
        YAML
        gemspec_path = dir / "hola.gemspec"
        gemspec_path.write <<~RUBY
          Gem::Specification.new do |s|
            s.name        = "hola"
            s.version     = "0.0.0"
            s.summary     = "Hola!"
            s.description = "A simple hello world gem"
            s.authors     = ["Nick Quaranto"]
            s.email       = "nick@quaran.to"
            s.files       = ["lib/hola.rb", "sig/hola.rbs"]
            s.homepage    =
              "https://rubygems.org/gems/hola"
            s.license       = "MIT"
            s.add_dependency "ast", "> 2"
          end
        RUBY
        (dir/"sig").mkdir

        bundle_install(:gemspec, "abbrev", "bigdecimal", "logger", "tsort")
        stdout, _ = run_rbs_collection("install", bundler: true)

        assert_match(/Installing ast:(\d(\.\d)*)/, stdout)
        refute_match(/^Using hola:(\d(\.\d)*)/, stdout)

        assert dir.join('rbs_collection.lock.yaml').exist?
        assert dir.join('gem_rbs_collection/ast').exist?
      end
    end
  end

  def test_collection_install__mutex_m__config__bundled
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}

          gems:
          - name: mutex_m
        YAML

        bundle_install("logger", "tsort", ["mutex_m", ">= 0.3.0"])
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        refute_match(/`mutex_m` as a stdlib in rbs-gem is deprecated./, stderr)

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Rubygems, lockfile.gems["mutex_m"][:source]
      end
    end
  end

  def test_collection_install__mutex_m__config__no_bundled
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}

          gems:
          - name: mutex_m
        YAML

        bundle_install("logger", "tsort", ["mutex_m", "0.2.0"])
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        assert_include stderr, '`mutex_m` as a stdlib in rbs-gem is deprecated.'
        assert_include stderr, 'Add `mutex_m` (>= 0.3.0) to the dependency of your Ruby program to use the gem-bundled type definition.'

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["mutex_m"][:source]
      end
    end
  end

  def test_collection_install__mutex_m__config__stdlib_source
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}

          gems:
          - name: mutex_m
            source:
              type: stdlib
        YAML

        bundle_install("logger", "tsort")
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        assert_include stderr, '`mutex_m` as a stdlib in rbs-gem is deprecated.'
        assert_include stderr, 'Add `mutex_m` (>= 0.3.0) to the dependency of your Ruby program to use the gem-bundled type definition.'

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["mutex_m"][:source]
      end
    end
  end

  def test_collection_install__mutex_m__bundled
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}
        YAML

        bundle_install("logger", "tsort", ["mutex_m", ">= 0.3.0"])
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        refute_match(/`mutex_m` as a stdlib in rbs-gem is deprecated./, stderr)

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Rubygems, lockfile.gems["mutex_m"][:source]
      end
    end
  end

  def test_collection_install__mutex_m__no_bundled
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}
        YAML

        bundle_install("logger", "tsort", ["mutex_m", "0.2.0"])
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        assert_include stderr, '`mutex_m` as a stdlib in rbs-gem is deprecated.'
        assert_include stderr, 'Add `mutex_m` (>= 0.3.0) to the dependency of your Ruby program to use the gem-bundled type definition.'

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["mutex_m"][:source]
      end
    end
  end

  def test_collection_install__mutex_m__dependency_no_bundled
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - type: local
              path: repo

          path: #{dir.join('gem_rbs_collection')}
        YAML

        (dir/"repo/true_string/0").mkpath
        (dir/"repo/true_string/0/manifest.yaml").write(<<~YAML)
          dependencies:
          - name: mutex_m
        YAML

        bundle_install("logger", "tsort", "true_string")  # true_string is a soutaro's gem that doesn't have sig directory

        _stdout, stderr = run_rbs_collection("install", bundler: true)

        assert_include stderr, '`mutex_m` is included in the RBS dependencies of `true_string`, but the type definition as a stdlib in rbs-gem is deprecated.'
        assert_include stderr, 'Add `mutex_m` (>= 0.3.0) to the dependency of your Ruby program to use the gem-bundled type definition.'

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["mutex_m"][:source]
      end
    end
  end

  def test_collection_install__mutex_m__rbs_dependency_and__gem_dependency
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir/"gem").mkpath
        (dir/"gem/hola.gemspec").write(<<~RUBY)
          Gem::Specification.new do |s|
            s.name        = "hola"
            s.version     = "0.0.0"
            s.summary     = "Hola!"
            s.description = "A simple hello world gem"
            s.authors     = ["Nick Quaranto"]
            s.email       = "nick@quaran.to"
            s.files       = ["lib/hola.rb", "sig/hola.rbs"]
            s.homepage    =
              "https://rubygems.org/gems/hola"
            s.license       = "MIT"
            s.add_runtime_dependency "mutex_m", ">= 0.3.0"
          end
        RUBY
        (dir/"gem/sig").mkpath
        (dir/"gem/sig/manifest.yaml").write(<<~YAML)
          dependencies:
          - name: mutex_m
        YAML

        bundle_install("logger", "tsort", ["hola", { path: "gem" }])

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}
        YAML

        _stdout, stderr = run_rbs_collection("install", bundler: true)

        assert_include stderr, '`mutex_m` is included in the RBS dependencies of `hola`, but the type definition as a stdlib in rbs-gem is deprecated.'
        assert_include stderr, 'Delete `mutex_m` from the RBS dependencies of `hola`.'

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Rubygems, lockfile.gems["mutex_m"][:source]
      end
    end
  end

  def test_collection_install__pathname_set
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)
        dir.join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}

          gems:
          - name: pathname
          - name: set
          - name: ast
          - name: cgi-escape
        YAML

        bundle_install('ast', 'logger', 'tsort')
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        assert_include stderr, 'Cannot find `set` gem.'

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_nil lockfile.gems["set"]
        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["pathname"][:source]
        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["cgi-escape"][:source]
        assert_instance_of RBS::Collection::Sources::Git, lockfile.gems["ast"][:source]
      end
    end
  end

  def test_collection_install__nongem_stdlib_no_warning
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)
        dir.join(RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: #{dir.join('gem_rbs_collection')}

          gems:
          - name: socket
          - name: pathname
        YAML

        bundle_install('ast', 'logger', 'tsort')

        # First install creates the lockfile with socket as stdlib
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["socket"][:source]
        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["pathname"][:source]

        # Second install with existing lockfile should not warn about nongem stdlibs
        _stdout, stderr = run_rbs_collection("install", bundler: true)

        refute_match(/Cannot find `socket` gem/, stderr)
        refute_match(/Cannot find `pathname` gem/, stderr)

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["socket"][:source]
        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["pathname"][:source]
      end
    end
  end

  def test_collection_install__set_pathname__manifest
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        dir = Pathname(dir)

        (dir + RBS::Collection::Config::PATH).write(<<~YAML)
          sources:
            - type: local
              path: repo

          path: #{dir.join('gem_rbs_collection')}
        YAML

        (dir/"repo/true_string/0").mkpath
        (dir/"repo/true_string/0/manifest.yaml").write(<<~YAML)
          dependencies:
          - name: set
          - name: pathname
          - name: cgi-escape
        YAML

        bundle_install("logger", "tsort", "true_string")  # true_string is a soutaro's gem that doesn't have sig directory

        _stdout, stderr = run_rbs_collection("install", bundler: true)

        assert_include stderr, '`set` is a part of the Ruby core library.'

        lockfile = RBS::Collection::Config::Lockfile.from_lockfile(
          lockfile_path: dir + "rbs_collection.lock.yaml",
          data: YAML.safe_load((dir + "rbs_collection.lock.yaml").read)
        )

        assert_nil lockfile.gems["set"]
        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["pathname"][:source]
        assert_instance_of RBS::Collection::Sources::Stdlib, lockfile.gems["cgi-escape"][:source]
        assert_instance_of RBS::Collection::Sources::Local, lockfile.gems["true_string"][:source]
      end
    end
  end

  def test_collection_clean
    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      config_path = dir + RBS::Collection::Config::PATH
      config_path.write("")

      RBS::Collection::Config.to_lockfile_path(config_path).write(<<~YAML)
        path: .gem_rbs_collection
        gems:
          - name: ast
            version: "2.4"
            source:
              type: git
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems
      YAML

      collection_dir = dir + ".gem_rbs_collection"
      (collection_dir + "ast/2.4").mkpath
      (collection_dir + "ast/2.4/ast.rbs").write("class Ast end")
      (collection_dir + "ast/2.3").mkpath
      (collection_dir + "rainbow/3.0").mkpath

      with_cli do |cli|
        assert_cli_success cli.run(["--collection", config_path.to_s, "collection", "clean"])
      end

      assert_predicate(collection_dir + "ast/2.4/ast.rbs", :file?)
      refute_predicate(collection_dir + "ast/2.3", :exist?)
      refute_predicate(collection_dir + "rainbow/3.0", :exist?)
    end
  end

  def test_subtract
    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      minuend = dir.join('minuend.rbs')
      minuend.write(<<~RBS)
        use A::B
        class C
          def x: () -> untyped
          def y: () -> untyped
        end
      RBS
      subtrahend = dir.join('subtrahend.rbs')
      subtrahend.write(<<~RBS)
        class C
          def x: () -> untyped
        end
      RBS

      with_cli do |cli|
        assert_cli_success cli.run(['subtract', minuend.to_s, subtrahend.to_s])
        assert_empty stderr.string
        assert_equal <<~RBS, stdout.string
          use A::B

          class C
            def y: () -> untyped
          end
        RBS
      end
    end
  end

  def test_subtract_several_subtrahends
    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      minuend = dir.join('minuend.rbs')
      minuend.write(<<~RBS)
        use A::B
        class C
          def x: () -> untyped
          def y: () -> untyped
          def z: () -> untyped
        end
      RBS
      subtrahend_1 = dir.join('subtrahend_1.rbs')
      subtrahend_1.write(<<~RBS)
        class C
          def x: () -> untyped
        end
      RBS
      subtrahend_2 = dir.join('subtrahend_2.rbs')
      subtrahend_2.write(<<~RBS)
        class C
          def y: () -> untyped
        end
      RBS

      with_cli do |cli|
        assert_cli_success {
          cli.run(['subtract', minuend.to_s, '--subtrahend', subtrahend_1.to_s, '--subtrahend', subtrahend_2.to_s])
        }
        assert_empty stderr.string
        assert_equal <<~RBS, stdout.string
          use A::B

          class C
            def z: () -> untyped
          end
        RBS
      end
    end
  end

  def test_subtract_write
    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      minuend = dir.join('minuend.rbs')
      minuend.write(<<~RBS)
        use A::B
        class C
          def x: () -> untyped
          def y: () -> untyped
        end
      RBS
      subtrahend = dir.join('subtrahend.rbs')
      subtrahend.write(<<~RBS)
        class C
          def x: () -> untyped
        end
      RBS

      with_cli do |cli|
        assert_cli_success cli.run(['subtract', '--write', minuend.to_s, subtrahend.to_s])
        assert_empty stderr.string
        assert_empty stdout.string
        assert_equal minuend.read, <<~RBS
          use A::B

          class C
            def y: () -> untyped
          end
        RBS
      end
    end
  end


  def test_subtract_write_removes_definition_if_empty
    Dir.mktmpdir do |dir|
      dir = Pathname(dir)

      minuend = dir.join('minuend.rbs')
      minuend.write(<<~RBS)
        class C
          def x: () -> untyped
        end
      RBS
      subtrahend = dir.join('subtrahend.rbs')
      subtrahend.write(<<~RBS)
        class C
          def x: () -> untyped
        end
      RBS

      with_cli do |cli|
        assert_cli_success cli.run(['subtract', '--write', minuend.to_s, subtrahend.to_s])
        assert_empty stderr.string
        assert_empty stdout.string
        refute_predicate minuend, :exist?
    end
    end
  end

  def assert_rbs_test_no_errors cli, dir, arg_array
    args = ['-I', dir.to_s, 'test', *arg_array]
    exit_status = cli.run(args)
    assert_instance_of Integer, exit_status
    assert_predicate exit_status, :zero?
  end

  def mktmp_diff_case
    Dir.mktmpdir do |path|
      path = Pathname(path)

      dir1 = (path / "dir1")
      dir1.mkdir
      (dir1 / 'before.rbs').write(<<~RBS)
        class Foo
          def bar: () -> void
          def self.baz: () -> (Integer | String)
          def qux: (untyped) -> untyped
          def quux: () -> void

          CONST: Array[Integer]
        end
      RBS

      dir2 = (path / "dir2")
      dir2.mkdir
      (dir2 / 'after.rbs').write(<<~RBS)
        module Bar
          def bar: () -> void
        end

        module Baz
          def baz: (Integer) -> Integer?
        end

        class Foo
          include Bar
          extend Baz
          alias quux bar
          CONST: Array[String]
        end
      RBS

      yield dir1, dir2
    end
  end

  def test_diff_markdown
    mktmp_diff_case do |dir1, dir2|
      with_cli do |cli|
        assert_cli_success {
          cli.run(['diff', '--format', 'markdown', '--type-name', 'Foo', '--before', dir1.to_s, '--after', dir2.to_s])
        }

        assert_equal <<~MARKDOWN, stdout.string
          | before | after |
          | --- | --- |
          | `def qux: (untyped) -> untyped` | `-` |
          | `def quux: () -> void` | `alias quux bar` |
          | `def self.baz: () -> (::Integer \\| ::String)` | `def self.baz: (::Integer) -> ::Integer?` |
          | `CONST: ::Array[::Integer]` | `CONST: ::Array[::String]` |
        MARKDOWN
      end
    end
  end

  def test_diff_diff
    mktmp_diff_case do |dir1, dir2|
      with_cli do |cli|
        assert_cli_success do
          cli.run(['diff', '--format', 'diff', '--type-name', 'Foo', '--before', dir1.to_s, '--after', dir2.to_s])
        end

        assert_equal <<~DIFF, stdout.string
          - def qux: (untyped) -> untyped
          + -

          - def quux: () -> void
          + alias quux bar

          - def self.baz: () -> (::Integer | ::String)
          + def self.baz: (::Integer) -> ::Integer?

          - CONST: ::Array[::Integer]
          + CONST: ::Array[::String]
        DIFF
      end
    end
  end
end
