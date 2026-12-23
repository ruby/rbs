require_relative "test_helper"
require 'pathname'

class PathnameExtSingletonTest < Test::Unit::TestCase
  include TestHelper

  library 'pathname'
  testing 'singleton(::Pathname)'

  def test_version
    assert_const_type "String", "Pathname::VERSION"
  end

  def test_mktmpdir
    assert_send_type "() { (Pathname) -> Integer } -> Integer",
                     Pathname, :mktmpdir do |_dir|
      1
    end
  end
end

class PathnameExtInstanceTest < Test::Unit::TestCase
  include TestHelper

  library 'pathname'
  testing '::Pathname'

  def test_find
    assert_send_type '() { (Pathname) -> untyped } -> nil',
                     Pathname(__dir__), :find do end
    assert_send_type '(ignore_error: bool) -> Enumerator[Pathname, nil]',
                     Pathname(__dir__), :find, ignore_error: true
    assert_send_type '(ignore_error: Symbol) -> Enumerator[Pathname, nil]',
                     Pathname(__dir__), :find, ignore_error: :true
    assert_send_type '() -> Enumerator[Pathname, nil]',
                     Pathname(__dir__), :find
  end

  def test_path
    assert_send_type '() -> String',
                     Pathname(__dir__), :path
  end

  def test_rmtree
    Dir.mktmpdir do |dir|
      target = Pathname(dir).join('target')
      target.mkdir
      assert_send_type '() -> Pathname',
                       target, :rmtree

      target.mkdir
      assert_send_type '(noop: bool, verbose: bool, secure: bool) -> Pathname',
                       target, :rmtree, noop: false, verbose: false, secure: true
    end
  end
end
