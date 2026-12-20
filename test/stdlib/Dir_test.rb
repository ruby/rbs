require_relative "test_helper"

class DirSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::Dir)"

  def test_new
    assert_send_type "(::String) -> ::Dir", Dir, :new, "."
    assert_send_type "(::ToStr) -> ::Dir", Dir, :new, ToStr.new("..")

    assert_send_type "(::String, encoding: ::Encoding) -> ::Dir",
                     Dir, :new, ".", encoding: Encoding::UTF_8
    assert_send_type "(::String, encoding: ::String) -> ::Dir",
                     Dir, :new, ".", encoding: "ASCII-8BIT"
    assert_send_type "(::String, encoding: ::ToStr) -> ::Dir",
                     Dir, :new, ".", encoding: ToStr.new("ASCII-8BIT")
    assert_send_type "(::String, encoding: nil) -> ::Dir",
                     Dir, :new, ".", encoding: nil
  end

  def test_square_bracket
    assert_send_type "(::String) -> ::Array[::String]",
                     Dir, :[], "*/*"
    assert_send_type "(::ToStr) -> ::Array[::String]",
                     Dir, :[], ToStr.new("*/*")
  end

  def test_chdir
    dir = Dir.pwd

    begin
      assert_send_type "() -> Integer",
                      Dir, :chdir
      assert_send_type "(::String) -> Integer",
                      Dir, :chdir, __dir__
      assert_send_type "(::ToStr) -> Integer",
                      Dir, :chdir, ToStr.new(__dir__)
      assert_send_type "(::ToStr) { (::String) -> 30 } -> 30",
                      Dir, :chdir, ToStr.new(__dir__) do 30 end
    ensure
      Dir.chdir(dir)
    end
  end

  def test_children
    assert_send_type "(::ToStr) -> ::Array[::String]",
                     Dir, :children, ToStr.new(__dir__)
    assert_send_type "(::ToStr, encoding: Encoding) -> ::Array[::String]",
                     Dir, :children, ToStr.new(__dir__), encoding: Encoding::UTF_8
    assert_send_type "(::ToStr, encoding: ::ToStr) -> ::Array[::String]",
                     Dir, :children, ToStr.new(__dir__), encoding: ToStr.new("UTF-8")
    assert_send_type "(::ToStr, encoding: nil) -> ::Array[::String]",
                     Dir, :children, ToStr.new(__dir__), encoding: nil
  end

  def test_delete
    Dir.mktmpdir do |d|
      File.join(d, "foo").tap do |path|
        Dir.mkdir path
        assert_send_type "(::ToStr) -> ::Integer",
                         Dir, :delete, ToStr.new(path)
      end

      File.join(d, "bar").tap do |path|
        Dir.mkdir path
        assert_send_type "(::ToStr) -> ::Integer",
                         Dir, :rmdir, ToStr.new(path)
      end

      if_ruby("4.1"..) do
        # Keep `d` non-empty, so that removing the parents stops there
        File.write(File.join(d, "keep"), "")

        File.join(d, "baz", "qux").tap do |path|
          Dir.mkdir path, parents: true
          assert_send_type "(::String, parents: bool) -> ::Integer",
                           Dir, :unlink, path, parents: false
          assert_send_type "(::String, parents: bool, ignore_non_empty: bool) -> ::Integer",
                           Dir, :rmdir, d, parents: true, ignore_non_empty: true
          assert_send_type "(::String, parents: bool, ignore_non_empty: :parents) -> ::Integer",
                           Dir, :delete, File.join(d, "baz"), parents: true, ignore_non_empty: :parents
        end
      end
    end
  end

  def test_each_child
    assert_send_type "(::String) { (::String) -> 3 } -> nil",
                     Dir, :each_child, "." do 3 end
    assert_send_type "(::ToStr, encoding: nil) { (::String) -> 3 } -> nil",
                     Dir, :each_child, ToStr.new("."), encoding: nil do 3 end

    assert_send_type "(::String) -> ::Enumerator[::String, void]",
                     Dir, :each_child, "."
  end

  def test_empty?
    assert_send_type "(::String) -> bool",
                     Dir, :empty?, "."
    assert_send_type "(::ToStr) -> bool",
                     Dir, :empty?, ToStr.new("../")
  end

  def test_entries
    assert_send_type "(::String) -> ::Array[::String]",
                     Dir, :entries, ".."
    assert_send_type "(::ToStr, encoding: ::Encoding) -> ::Array[::String]",
                     Dir, :entries, ToStr.new(".."), encoding: Encoding::UTF_8
    assert_send_type "(::ToStr, encoding: ::Encoding) -> ::Array[::String]",
                     Dir, :entries, ToStr.new(".."), encoding: Encoding::UTF_8
  end

  def test_exist?
    with_path.and(with_io) do |path|
      assert_send_type "(::path | ::io) -> bool",
                       Dir, :exist?, path
    end
  end

  def test_fchdir
    dir = Dir.new(Dir.pwd)
    fd = dir.fileno

    with_int(fd) do |int|
      assert_send_type(
        "(::int) -> ::Integer",
        Dir, :fchdir, int
      )

      assert_send_type(
        "(::int) { () -> ::String } -> ::String",
        Dir, :fchdir, int, &proc { "string" }
      )
    end
  ensure
    dir&.close
  end

  def test_foreach
    assert_send_type "(::String) { (::String) -> 3 } -> nil",
                     Dir, :foreach, "." do 3 end
    assert_send_type "(::ToStr, encoding: nil) { (::String) -> 3 } -> nil",
                     Dir, :foreach, ToStr.new("."), encoding: nil do 3 end

    assert_send_type "(::String) -> ::Enumerator[::String, nil]",
                     Dir, :foreach, "."
  end

  def test_for_fd
    assert_send_type("(::int) -> ::Dir",
                     Dir, :for_fd, IO.sysopen(Dir.pwd)).close
    assert_send_type("(::int) -> ::Dir",
                     Dir, :for_fd, ToInt.new(IO.sysopen(Dir.pwd))).close
  end

  def test_getwd
    assert_send_type "() -> ::String",
                     Dir, :getwd
  end

  def test_glob
    assert_send_type "(::String) -> ::Array[::String]",
                     Dir, :glob, "**/*.rbs"
    assert_send_type "(::Array[::ToStr], Integer, base: ::ToStr) -> ::Array[::String]",
                     Dir, :glob, [ToStr.new("test_*.rb")], 0, base: ToStr.new(__dir__)
    assert_send_type "(::String) { (::String) -> 3 } -> nil",
                     Dir, :glob, "**/*.rbs" do 3 end

    with_int File::FNM_DOTMATCH do |flags|
      assert_send_type "(::String, flags: ::int) -> ::Array[::String]",
                       Dir, :glob, "*", flags: flags
      assert_send_type "(::String, ::Integer, flags: ::int, base: ::String) -> ::Array[::String]",
                       Dir, :glob, "*", 0, flags: flags, base: __dir__
      assert_send_type "(::String, flags: ::int) { (::String) -> 3 } -> nil",
                       Dir, :glob, "*", flags: flags do 3 end
    end
  end

  def test_home
    assert_send_type "() -> ::String",
                     Dir, :home
    assert_send_type "(::ToStr) -> ::String",
                     Dir, :home, ToStr.new("root")
  end

  def test_mkdir
    Dir.mktmpdir do |path|
      assert_send_type "(::String) -> ::Integer",
                       Dir, :mkdir, File.join(path, "foo")
      assert_send_type "(::String, ::Integer) -> ::Integer",
                       Dir, :mkdir, File.join(path, "bar"), 0700

      if_ruby("4.1"..) do
        assert_send_type "(::String, nil) -> ::Integer",
                         Dir, :mkdir, File.join(path, "baz"), nil
        count = 0
        with_int(0700) do |perm|
          assert_send_type "(::String, perm: int) -> ::Integer",
                           Dir, :mkdir, File.join(path, "qux#{count += 1}"), perm: perm
        end
        assert_send_type "(::String, parents: bool) -> ::Integer",
                         Dir, :mkdir, File.join(path, "a", "b"), parents: true
        assert_send_type "(::String, parents: bool) -> ::Integer",
                         Dir, :mkdir, File.join(path, "a", "b"), parents: true
      end
    end
  end

  def test_open
    assert_send_type "(::String) -> ::Dir",
                     Dir, :open, "."
    assert_send_type "(::String, encoding: String) -> ::Dir",
                     Dir, :open, ".", encoding: 'UTF-8'
    assert_send_type "(::ToStr, encoding: Encoding) -> ::Dir",
                     Dir, :open, ToStr.new("."), encoding: Encoding::UTF_8
    assert_send_type "(::ToStr) { (::Dir) -> 31 } -> 31",
                     Dir, :open, ToStr.new(".") do 31 end
    assert_send_type "(::String, encoding: String) { (::Dir) -> 31 } -> 31",
                     Dir, :open, ".", encoding: 'UTF-8' do 31 end
  end

  def test_pwd
    assert_send_type "() -> ::String",
                     Dir, :pwd
  end

  def test_scan
    if_ruby("4.1"..) do
      assert_send_type "(::ToPath) -> ::Array[[::String, ::Dir::entry_type]]",
                       Dir, :scan, ToPath.new(__dir__)
      assert_send_type "(::String, encoding: ::Encoding) -> ::Array[[::String, ::Dir::entry_type]]",
                       Dir, :scan, __dir__, encoding: Encoding::UTF_8
      assert_send_type "(::String, encoding: ::ToStr) -> ::Array[[::String, ::Dir::entry_type]]",
                       Dir, :scan, __dir__, encoding: ToStr.new("UTF-8")
      assert_send_type "(::String, encoding: nil) -> ::Array[[::String, ::Dir::entry_type]]",
                       Dir, :scan, __dir__, encoding: nil

      assert_send_type "(::ToPath) { (::String, ::Dir::entry_type) -> 3 } -> nil",
                       Dir, :scan, ToPath.new(__dir__) do 3 end
      assert_send_type "(::String, encoding: nil) { (::String, ::Dir::entry_type) -> 3 } -> nil",
                       Dir, :scan, __dir__, encoding: nil do 3 end
    end
  end
end

class DirInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::Dir"

  def test_chdir
    dir = Dir.new(Dir.pwd)

    assert_send_type(
      "() -> Integer",
      dir, :chdir
    )

    assert_send_type(
      "() { () -> String } -> String",
      dir, :chdir, &proc { "hello" }
    )
  end

  def test_children
    assert_send_type "() -> ::Array[::String]",
                     Dir.new("."), :children
  end

  def test_close
    assert_send_type "() -> nil",
                     Dir.new("."), :close
  end

  def test_each
    assert_send_type "() { (::String) -> 11 } -> ::Dir",
                     Dir.new("."), :each do 11 end
    assert_send_type "() -> ::Enumerator[::String, ::Dir]",
                     Dir.new("."), :each
  end

  def test_each_child
    assert_send_type "() { (::String) -> 11 } -> ::Dir",
                     Dir.new("."), :each_child do 11 end
    assert_send_type "() -> ::Enumerator[::String, ::Dir]",
                     Dir.new("."), :each_child
  end

  def test_fileno
    assert_send_type "() -> ::Integer",
                     Dir.new("."), :fileno
  end

  def test_inspect
    assert_send_type "() -> ::String",
                     Dir.new("."), :inspect
  end

  def test_path
    assert_send_type "() -> ::String",
                     Dir.new("/"), :path
    assert_send_type "() -> ::String",
                     Dir.new("/"), :to_path
  end

  def test_pos
    assert_send_type "() -> ::Integer",
                     Dir.new("/"), :pos

    assert_send_type "(::Integer) -> ::Integer",
                     Dir.new("/"), :pos=, 1
  end

  def test_read
    Dir.mktmpdir do |path|
      dir = Dir.new(path)
      assert_send_type "() -> ::String",
                       dir, :read
      assert_send_type "() -> ::String",
                       dir, :read
      assert_send_type "() -> nil",
                       dir, :read
    end
  end

  def test_rewind
    assert_send_type "() -> ::Dir",
                     Dir.new(__dir__), :rewind
  end

  def test_scan
    if_ruby("4.1"..) do
      assert_send_type "() -> ::Array[[::String, ::Dir::entry_type]]",
                       Dir.new(__dir__), :scan
      assert_send_type "() { (::String, ::Dir::entry_type) -> 3 } -> nil",
                       Dir.new(__dir__), :scan do 3 end
    end
  end

  def test_seek
    assert_send_type "(::Integer) -> ::Dir",
                     Dir.new(__dir__), :seek, 1
  end

  def test_tel
    assert_send_type "() -> ::Integer",
                     Dir.new(__dir__), :tell
  end
end
