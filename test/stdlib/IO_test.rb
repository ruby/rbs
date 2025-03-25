require_relative "test_helper"
require 'tempfile'
require 'etc'
require 'fcntl'

require "io/wait"

class IOSingletonTest < Test::Unit::TestCase
  include TestHelper

  testing "singleton(::IO)"

  def test_binread
    assert_send_type "(String) -> String",
                     IO, :binread, File.expand_path(__FILE__)
    assert_send_type "(Pathname) -> String",
                     IO, :binread, Pathname(File.expand_path(__FILE__))
    assert_send_type "(String, Integer) -> String",
                     IO, :binread, File.expand_path(__FILE__), 3
    assert_send_type "(String, Integer, Integer) -> String",
                     IO, :binread, File.expand_path(__FILE__), 3, 0
    assert_send_type "(String, Integer?, Integer) -> String",
                     IO, :binread, File.expand_path(__FILE__), nil, 3
    with_int(3) do |len|
      assert_send_type "(String, int, nil) -> String",
                       IO, :binread, File.expand_path(__FILE__), len, nil
    end
  end

  def test_binwrite
    Dir.mktmpdir do |dir|
      filename = File.join(dir, "some_file")
      content = "foo"

      assert_send_type "(String, String) -> Integer",
                       IO, :binwrite, filename, content
      assert_send_type "(Pathname, String) -> Integer",
                       IO, :binwrite, Pathname(filename), content
      assert_send_type "(String, String, Integer) -> Integer",
                       IO, :binwrite, filename, content, 0
      assert_send_type "(String, String, mode: String) -> Integer",
                       IO, :binwrite, filename, content, mode: "a"
      assert_send_type "(String, String, Integer, mode: String) -> Integer",
                       IO, :binwrite, filename, content, 0, mode: "a"
      assert_send_type "(String, String, flags: Integer, perm: Integer) -> Integer",
                       IO, :binwrite, filename, content, flags: File::CREAT, perm: 0o644
      assert_send_type "(String, String, open_args: Array[String]) -> Integer",
                       IO, :binwrite, filename, content, open_args: ["w"]
      assert_send_type "(String, String, nil, mode: ToStr) -> Integer",
                       IO, :binwrite, filename, content, nil, mode: ToStr.new("a")
      assert_send_type "(String, String, ToInt, mode: ToInt) -> Integer",
                       IO, :binwrite, filename, content, ToInt.new(0), mode: ToInt.new(File::WRONLY | File::APPEND)
    end
  end

  def test_read
    assert_send_type "(String) -> String",
                     IO, :read, File.expand_path(__FILE__)
    assert_send_type "(Pathname) -> String",
                     IO, :read, Pathname(File.expand_path(__FILE__))
    assert_send_type "(String, Integer) -> String",
                     IO, :read, File.expand_path(__FILE__), 3
    assert_send_type "(String, Integer, Integer) -> String",
                     IO, :read, File.expand_path(__FILE__), 3, 0
    assert_send_type "(String, Integer, nil) -> String",
                     IO, :read, File.expand_path(__FILE__), 3, nil
    assert_send_type "(String, nil) -> String",
                     IO, :read, File.expand_path(__FILE__), nil
    assert_send_type "(String, nil, Integer) -> String",
                     IO, :read, File.expand_path(__FILE__), nil, File.size(__FILE__)
    assert_send_type "(String, open_args: Array[String]) -> String",
                     IO, :read, File.expand_path(__FILE__), open_args: ["r"]
    assert_send_type "(String, encoding: ToStr) -> String",
                     IO, :read, File.expand_path(__FILE__), encoding: ToStr.new("UTF-8")
    assert_send_type "(String, Integer, Integer) -> nil",
                     IO, :read, File.expand_path(__FILE__), 3, File.size(__FILE__)
    with_int(3) do |len|
      assert_send_type "(String, int, int, mode: ToStr) -> String",
                       IO, :read, File.expand_path(__FILE__), len, ToInt.new(0), mode: ToStr.new("r")
    end
  end

  def test_write
    Dir.mktmpdir do |dir|
      filename = File.join(dir, "some_file")
      content = "foo"

      assert_send_type "(String, String) -> Integer",
                       IO, :write, filename, content
      assert_send_type "(Pathname, String) -> Integer",
                       IO, :write, Pathname(filename), content
      assert_send_type "(String, String, Integer) -> Integer",
                       IO, :write, filename, content, 0
      assert_send_type "(String, String, mode: String) -> Integer",
                       IO, :write, filename, content, mode: "a"
      assert_send_type "(String, String, Integer, mode: String) -> Integer",
                       IO, :write, filename, content, 0, mode: "a"
      assert_send_type "(String, String, flags: Integer, perm: Integer) -> Integer",
                       IO, :write, filename, content, flags: File::CREAT, perm: 0o644
      assert_send_type "(String, String, open_args: Array[String]) -> Integer",
                       IO, :write, filename, content, open_args: ["w"]
      assert_send_type "(String, String, nil, mode: ToStr) -> Integer",
                       IO, :write, filename, content, nil, mode: ToStr.new("a")
      assert_send_type "(String, String, ToInt) -> Integer",
                       IO, :write, filename, content, ToInt.new(0)
    end
  end

  def test_open
    Dir.mktmpdir do |dir|
      assert_send_type "(Integer) -> IO",
                       IO, :open, IO.sysopen(File.expand_path(__FILE__))
      assert_send_type "(ToInt, String) -> IO",
                       IO, :open, ToInt.new(IO.sysopen(File.expand_path(__FILE__))), "r"
      assert_send_type "(Integer) { (IO) -> Integer } -> Integer",
                       IO, :open, IO.sysopen(File.expand_path(__FILE__)), &proc {|io| io.read.size }

      assert_send_type(
        "(ToInt, path: String) -> IO",
        IO, :open, ToInt.new(IO.sysopen(File.expand_path(__FILE__))), path: "<<TEST>>"
      )
      assert_send_type(
        "(Integer, nil, flags: Integer) -> IO",
        IO, :open, IO.sysopen(File.expand_path(__FILE__)), nil, flags: File::RDONLY
      )
      assert_send_type(
        "(Integer, String, external_encoding: ToStr) { (IO) -> Encoding? } -> Encoding?",
        IO, :open, IO.sysopen(File.expand_path(__FILE__)), "r", external_encoding: ToStr.new("UTF-8"), &proc {|io| io.external_encoding }
      )
    end
  end

  def test_popen
    with_string("#{RUBY_EXECUTABLE} -v") do |command|
      assert_send_type(
        "(string) { (IO) -> nil } -> nil",
        IO, :popen, command, &proc { nil }
      )

      assert_send_type(
        "(Hash[String, String], string) { (IO) -> nil } -> nil",
        IO, :popen, { "RUBYOPT" => "-I lib" }, command, &proc { nil }
      )
    end

    with_string("ruby") do |ruby|
      with_array(ruby, "-v") do |cmd|
        assert_send_type(
          "(array[string]) { (IO) -> nil } -> nil",
          IO, :popen, cmd, &proc { nil }
        )

        assert_send_type(
          "(Hash[String, String], array[string]) { (IO) -> nil } -> nil",
          IO, :popen, { "RUBYOPT" => "-I lib" }, cmd, &proc { nil }
        )
      end
    end

    assert_send_type(
      "(String, err: [:child, :out]) { (IO) -> nil } -> nil",
      IO, :popen, "#{RUBY_EXECUTABLE} -v", err: [:child, :out], &proc { nil }
    )
    assert_send_type(
      "(String, chdir: Pathname) { (IO) -> nil } -> nil",
      IO, :popen, "#{RUBY_EXECUTABLE} -v", chdir: Pathname(Dir.pwd), &proc { nil }
    )
  end

  def test_copy_stream
    Dir.mktmpdir do |dir|
      src_name = File.join(dir, "src_file").tap { |f| IO.write(f, "foo") }
      dst_name = File.join(dir, "dst_file")

      assert_send_type "(String, String) -> Integer",
                       IO, :copy_stream, src_name, dst_name
      assert_send_type "(String, String, Integer) -> Integer",
                       IO, :copy_stream, src_name, dst_name, 1
      assert_send_type "(String, String, Integer, Integer) -> Integer",
                       IO, :copy_stream, src_name, dst_name, 1, 0
      assert_send_type "(String, String, Integer?, Integer) -> Integer",
                       IO, :copy_stream, src_name, dst_name, nil, 1
      assert_send_type "(Pathname, Pathname, ToInt, nil) -> Integer",
                       IO, :copy_stream, Pathname(src_name), Pathname(dst_name), ToInt.new(1), nil
      assert_send_type "(String, String, nil, ToInt) -> Integer",
                       IO, :copy_stream, src_name, dst_name, nil, ToInt.new(0)

      File.open(dst_name, "w") do |dst_io|
        assert_send_type "(String, IO) -> Integer",
                         IO, :copy_stream, src_name, dst_io
        assert_send_type "(String, IO, Integer) -> Integer",
                         IO, :copy_stream, src_name, dst_io, 1
        assert_send_type "(String, IO, Integer, Integer) -> Integer",
                         IO, :copy_stream, src_name, dst_io, 1, 0
      end

      File.open(src_name) do |src_io|
        assert_send_type "(IO, String) -> Integer",
                         IO, :copy_stream, src_io, dst_name
        assert_send_type "(IO, String, Integer) -> Integer",
                         IO, :copy_stream, src_io, dst_name, 1
        assert_send_type "(IO, String, Integer, Integer) -> Integer",
                         IO, :copy_stream, src_io, dst_name, 1, 0
      end

      File.open(src_name) do |src_io|
        File.open(dst_name, "w") do |dst_io|
          assert_send_type "(IO, IO) -> Integer",
                           IO, :copy_stream, src_io, dst_io
          assert_send_type "(IO, IO, Integer) -> Integer",
                           IO, :copy_stream, src_io, dst_io, 1
          assert_send_type "(IO, IO, Integer, Integer) -> Integer",
                           IO, :copy_stream, src_io, dst_io, 1, 0
        end
      end

      File.open(src_name) do |src_io|
        reader = Object.new
        reader.define_singleton_method(:read) {|length, outbuf| src_io.read(length, outbuf) }
        writer = Object.new
        writer.define_singleton_method(:write) {|data| data.bytesize }
        assert_send_type "(IO::_CopyStreamReader, IO::_CopyStreamWriter) -> Integer",
                         IO, :copy_stream, reader, writer
      end

      File.open(src_name) do |src_io|
        reader = Object.new
        reader.define_singleton_method(:readpartial) {|maxlen, outbuf| src_io.readpartial(maxlen, outbuf) }
        assert_send_type "(IO::_CopyStreamReaderPartial, String) -> Integer",
                         IO, :copy_stream, reader, dst_name
      end
    end
  end

  def test_new
    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(Integer) -> IO",
        IO, :new, fd
      )
    end

    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(ToInt, ToStr, path: ToStr) -> IO",
        IO, :new, ToInt.new(fd), ToStr.new("r"), path: ToStr.new("<<TEST>>")
      )
    end

    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(Integer, path: nil) -> IO",
        IO, :new, fd, path: nil
      )
    end

    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(Integer, nil, mode: Integer, flags: Integer) -> IO",
        IO, :new, fd, nil, mode: File::RDONLY, flags: File::RDONLY
      )
    end

    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(Integer, mode: nil) -> IO",
        IO, :new, fd, mode: nil
      )
    end

    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(Integer, String, external_encoding: ToStr, internal_encoding: ToStr) -> IO",
        IO, :new, fd, "r", external_encoding: ToStr.new("UTF-8"), internal_encoding: ToStr.new("ISO-8859-1")
      )
    end

    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(Integer, String, encoding: ToStr) -> IO",
        IO, :new, fd, "r", encoding: ToStr.new("UTF-8:ISO-8859-1")
      )
    end
  end

  def test_for_fd
    IO.sysopen(File.expand_path(__FILE__)).tap do |fd|
      assert_send_type(
        "(Integer, String, encoding: ToStr) -> IO",
        IO, :for_fd, fd, "r", encoding: ToStr.new("UTF-8")
      )
    end
  end

  def test_pipe
    r, w = assert_send_type "() -> [IO, IO]",
                            IO, :pipe
    r.close
    w.close

    assert_send_type "() { ([IO, IO]) -> Integer } -> Integer",
                     IO, :pipe do |r, w| r.close; w.close; 1 end

    assert_send_type "(ToStr, ToStr) { ([IO, IO]) -> Integer } -> Integer",
                     IO, :pipe, ToStr.new("UTF-8"), ToStr.new("ISO-8859-1") do |r, w| r.close; w.close; 1 end
    assert_send_type "(String, invalid: :replace) { ([IO, IO]) -> Integer } -> Integer",
                     IO, :pipe, "BOM|UTF-8:ISO-8859-1", invalid: :replace do |r, w| r.close; w.close; 1 end
    assert_send_type "(String, String, invalid: :replace, undef: :replace, replace: String) { ([IO, IO]) -> Integer } -> Integer",
                     IO, :pipe, "UTF-8", "ISO-8859-1", invalid: :replace, undef: :replace, replace: "?" do |r, w| r.close; w.close; 1 end
    assert_send_type "(String, newline: :universal) { ([IO, IO]) -> Integer } -> Integer",
                     IO, :pipe, "UTF-8:ISO-8859-1", newline: :universal do |r, w| r.close; w.close; 1 end
    assert_send_type "(binmode: bool) { ([IO, IO]) -> Integer } -> Integer",
                     IO, :pipe, binmode: true do |r, w| r.close; w.close; 1 end
    assert_send_type "(textmode: bool) { ([IO, IO]) -> Integer } -> Integer",
                     IO, :pipe, textmode: true do |r, w| r.close; w.close; 1 end
  end

  def test_select
    if_ruby "3.0.0"..."3.2.0" do
      with_timeout.and_nil do |timeout|
        r, w = IO.pipe
        assert_send_type "(Array[IO], nil, nil, Time::_Timeout?) -> nil",
          IO, :select, [r], nil, nil, timeout
        assert_send_type "(nil, Array[IO]) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, nil, [w]
        assert_send_type "(nil, Array[IO], Array[IO]) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, nil, [w], [r]
        assert_send_type "(nil, Array[IO], Array[IO], Time::_Timeout?) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, nil, [w], [r], timeout
        w.write("x")
        assert_send_type "(Array[IO], nil, nil, Time::_Timeout?) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, [r], nil, nil, timeout
        assert_send_type "(Array[IO], nil, nil, nil) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, [r], nil, nil, nil
        assert_send_type "(Array[IO], Array[IO]) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, [r], [w]
        assert_send_type "(Array[IO], Array[IO], Array[IO]) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, [r], [w], [r]
        assert_send_type "(Array[IO], Array[IO], Array[IO], Time::_Timeout?) -> [Array[IO], Array[IO], Array[IO]]",
          IO, :select, [r], [w], [r], timeout
      ensure
        r.close
        w.close
      end
    end
  end

  def test_sysopen
    Dir.mktmpdir do |dir|
      file = File.join(dir, "some_file")
      File.write(file, "")

      with_path(file) do |path|
        IO.for_fd(assert_send_type("(path) -> Integer", IO, :sysopen, path)).close
        IO.for_fd(assert_send_type("(path, nil) -> Integer", IO, :sysopen, path, nil)).close

        with_string("r") do |mode|
          IO.for_fd(assert_send_type("(path, string) -> Integer", IO, :sysopen, path, mode)).close
        end

        with_int(File::RDONLY) do |mode|
          IO.for_fd(assert_send_type("(path, int) -> Integer", IO, :sysopen, path, mode)).close
        end

        with_int(0o644).and_nil do |perm|
          IO.for_fd(assert_send_type("(path, String, int?) -> Integer", IO, :sysopen, path, "r", perm)).close
          IO.for_fd(assert_send_type("(path, Integer, int?) -> Integer", IO, :sysopen, path, File::RDONLY, perm)).close
        end
      end
    end
  end

  def test_readlines
    path = File.expand_path(__FILE__)

    assert_send_type "(String) -> Array[String]",
                     IO, :readlines, path
    assert_send_type "(String, String) -> Array[String]",
                     IO, :readlines, path, "\n"
    assert_send_type "(String, nil) -> Array[String]",
                     IO, :readlines, path, nil
    assert_send_type "(String, ToStr) -> Array[String]",
                     IO, :readlines, path, ToStr.new("\n")
    assert_send_type "(String, String, Integer) -> Array[String]",
                     IO, :readlines, path, "\n", 100
    assert_send_type "(String, nil, Integer) -> Array[String]",
                     IO, :readlines, path, nil, 100
    assert_send_type "(String, String, nil) -> Array[String]",
                     IO, :readlines, path, "\n", nil
    assert_send_type "(String, Integer) -> Array[String]",
                     IO, :readlines, path, 100
    assert_send_type "(String, ToInt) -> Array[String]",
                     IO, :readlines, path, ToInt.new(100)
    assert_send_type "(String, Integer, chomp: bool) -> Array[String]",
                     IO, :readlines, path, 100, chomp: true
  end

  def test_foreach
    path = File.expand_path(__FILE__)

    assert_send_type "(String) { (String) -> void } -> nil",
                     IO, :foreach, path do end
    assert_send_type "(String, nil) { (String) -> void } -> nil",
                     IO, :foreach, path, nil do end
    assert_send_type "(String, nil, Integer) { (String) -> void } -> nil",
                     IO, :foreach, path, nil, 100 do end
    assert_send_type "(String, String, nil) { (String) -> void } -> nil",
                     IO, :foreach, path, "\n", nil do end
    assert_send_type "(String, Integer) { (String) -> void } -> nil",
                     IO, :foreach, path, 100 do end
    assert_send_type "(String, Integer, chomp: bool) { (String) -> void } -> nil",
                     IO, :foreach, path, 100, chomp: true do end

    assert_send_type "(String) -> Enumerator[String, nil]",
                     IO, :foreach, path
    assert_send_type "(String, nil) -> Enumerator[String, nil]",
                     IO, :foreach, path, nil
    assert_send_type "(String, Integer) -> Enumerator[String, nil]",
                     IO, :foreach, path, 100
  end
end

class IOInstanceTest < Test::Unit::TestCase
  include TestHelper

  testing "::IO"

  def test_append_symbol
    Dir.mktmpdir do |dir|
      File.open(File.join(dir, "some_file"), "w") do |io|
        assert_send_type "(String) -> File",
                         io, :<<, "foo"
        assert_send_type "(Object) -> File",
                         io, :<<, Object.new
      end
    end
  end

  def test_pathconf
    IO.pipe do |r, w|
      assert_send_type "(Integer) -> Integer",
                       w, :pathconf, Etc::PC_PIPE_BUF
    end
  rescue NotImplementedError
    omit "Not implemented"
  end

  def test_advise
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(Symbol) -> nil",
                       io, :advise, :normal
      assert_send_type "(Symbol) -> nil",
                       io, :advise, :sequential
      assert_send_type "(Symbol) -> nil",
                       io, :advise, :random
      assert_send_type "(Symbol) -> nil",
                       io, :advise, :willneed
      assert_send_type "(Symbol) -> nil",
                       io, :advise, :dontneed
      assert_send_type "(Symbol) -> nil",
                       io, :advise, :noreuse
      assert_send_type "(Symbol, Integer) -> nil",
                       io, :advise, :normal, 1
      assert_send_type "(Symbol, Integer, Integer) -> nil",
                       io, :advise, :normal, 1, 2
    end
  end

  def test_autoclose=
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(bool) -> bool",
                       io, :autoclose=, true
      assert_send_type "(bool) -> bool",
                       io, :autoclose=, false
      assert_send_type "(::Integer) -> ::Integer",
                       io, :autoclose=, 42
      assert_send_type "(nil) -> nil",
                       io, :autoclose=, nil
    end
  end

  def test_autoclose?
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "() -> bool",
                       io, :autoclose?
    end
  end

  def test_each_line
    # Read a small file: the type check of `Enumerator` gives up when it yields more than 10,000 elements.
    file = Tempfile.create("io-each-line")
    file.write("foo\nbar\nbaz\n")
    file.close
    path = file.path

    IO.open(IO.sysopen(path), path: "foo") do |io|
      assert_send_type(
        "() -> Enumerator[String, IO]",
        io, :each_line
      )
    end

    IO.open(IO.sysopen(path), path: "foo") do |io|
      assert_send_type(
        "() { (String) -> void } -> void",
        io, :each_line, &->(_x) { }
      )
    end

    IO.open(IO.sysopen(path), path: "foo") do |io|
      with_string("\n") do |sep|
        with_int(3) do |limit|
          with_boolish() do |chomp|
            assert_send_type(
              "(string, int, chomp: boolish) -> Enumerator[String, IO]",
              io, :each_line, sep, limit, chomp: chomp
            )
            assert_send_type(
              "(string, int, chomp: boolish) { (String) -> void } -> void",
              io, :each_line, sep, limit, chomp: chomp, &->(_x) { }
            )
            end
        end
      end
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(nil) { (String) -> void } -> IO",
                       io, :each_line, nil do end
      assert_send_type "(nil, Integer) { (String) -> void } -> IO",
                       io, :each_line, nil, 100 do end
      assert_send_type "(String, nil) { (String) -> void } -> IO",
                       io, :each_line, "\n", nil do end
      assert_send_type "(Integer) { (String) -> void } -> IO",
                       io, :each_line, 100 do end
      assert_send_type "(ToInt) { (String) -> void } -> IO",
                       io, :each_line, ToInt.new(100) do end
      assert_send_type "(Integer, chomp: bool) { (String) -> void } -> IO",
                       io, :each_line, 100, chomp: true do end

      assert_send_type "(nil) -> Enumerator[String, IO]",
                       io, :each_line, nil
      assert_send_type "(Integer) -> Enumerator[String, IO]",
                       io, :each_line, 100
    end
  ensure
    File.unlink(path) if path
  end

  def test_external_encoding
    File.open(File.expand_path(__FILE__)) do |io|
      assert_send_type(
        "() -> Encoding",
        io, :external_encoding
      )
    end

    File.open(IO::NULL, "w") do |io|
      assert_send_type(
        "() -> nil",
        io, :external_encoding
      )
    end
  end

  def test_internal_encoding
    File.open(File.expand_path(__FILE__), "r:utf-8:euc-jp") do |io|
      assert_send_type(
        "() -> Encoding",
        io, :internal_encoding
      )
    end

    File.open(File.expand_path(__FILE__)) do |io|
      assert_send_type(
        "() -> nil",
        io, :internal_encoding
      )
    end
  end

  def test_pid
    IO.popen([RUBY_EXECUTABLE, "--disable=all", "-e", "exit"]) do |io|
      assert_send_type(
        "() -> Integer",
        io, :pid
      )
    end

    File.open(File.expand_path(__FILE__)) do |io|
      assert_send_type(
        "() -> nil",
        io, :pid
      )
    end
  end

  def test_path
    IO.open(IO.sysopen(File.expand_path(__FILE__)), path: "foo") do |io|
      assert_send_type(
        "() -> String",
        io, :path
      )
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__)), path: nil) do |io|
      assert_send_type(
        "() -> nil",
        io, :path
      )
    end
  end

  def test_to_path
    IO.open(IO.sysopen(File.expand_path(__FILE__)), path: "foo") do |io|
      assert_send_type(
        "() -> String",
        io, :to_path
      )
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__)), path: nil) do |io|
      assert_send_type(
        "() -> nil",
        io, :to_path
      )
    end
  end

  def test_read
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "() -> String",
                       io, :read
      assert_send_type "(Integer) -> String",
                       io, :read, 0
      assert_send_type "(Integer) -> nil",
                       io, :read, 1
      assert_send_type "(nil) -> String",
                       io, :read, nil
      assert_send_type "(nil, nil) -> String",
                       io, :read, nil, nil
      assert_send_type "(Integer, String) -> String",
                       io, :read, 0, +"buffer"
      assert_send_type "(Integer, String) -> nil",
                       io, :read, 1, +"buffer"
      assert_send_type "(Integer, nil) -> String?",
                       io, :read, 0, nil
      assert_send_type "(nil, String) -> String",
                       io, :read, nil, +"buffer"
    end
  end

  def test_readpartial
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(Integer) -> String",
                       io, :readpartial, 10
      assert_send_type "(Integer, nil) -> String",
                       io, :readpartial, 10, nil
      assert_send_type "(Integer, String) -> String",
                       io, :readpartial, 10, +"buffer"
    end
  end

  def test_read_nonblock
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(Integer) -> String",
                       io, :read_nonblock, 10
      assert_send_type "(Integer, nil) -> String",
                       io, :read_nonblock, 10, nil
      assert_send_type "(Integer, String) -> String",
                       io, :read_nonblock, 10, +"buffer"
    end

    IO.pipe do |r, w|
      assert_send_type "(Integer, exception: false) -> :wait_readable",
                       r, :read_nonblock, 1, exception: false
      w.write("ab")
      w.close
      assert_send_type "(Integer, exception: true) -> String",
                       r, :read_nonblock, 1, exception: true
      assert_send_type "(Integer, exception: bool) -> String",
                       r, :read_nonblock, 1, exception: false
      assert_send_type "(Integer, exception: false) -> nil",
                       r, :read_nonblock, 1, exception: false
    end
  end

  def test_write_nonblock
    IO.pipe do |_r, w|
      assert_send_type "(String) -> Integer",
                       w, :write_nonblock, "a"
      assert_send_type "(String, exception: true) -> Integer",
                       w, :write_nonblock, "a", exception: true
      assert_send_type "(String, exception: bool) -> Integer",
                       w, :write_nonblock, "a", exception: false
    end
  end

  def test_sysread
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(Integer) -> String",
                       io, :sysread, 1
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(Integer, nil) -> String",
                       io, :sysread, 1, nil
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(Integer, String) -> String",
                       io, :sysread, 1, +"buffer"
    end
  end

  def test_timeout
    io, _ = IO.pipe()

    assert_send_type(
      "(Integer) -> IO",
      io, :timeout=, 1
    )
    assert_send_type(
      "() -> Integer",
      io, :timeout
    )

    assert_send_type(
      "(Float) -> IO",
      io, :timeout=, 1.2
    )
    assert_send_type(
      "() -> Float",
      io, :timeout
    )

    assert_send_type(
      "(Rational) -> IO",
      io, :timeout=, 3r
    )
    assert_send_type(
      "() -> Rational",
      io, :timeout
    )

    assert_send_type(
      "(nil) -> IO",
      io, :timeout=, nil
    )
    assert_send_type(
      "() -> nil",
      io, :timeout
    )
  end

  def test_write
    Dir.mktmpdir do |dir|
      File.open(File.join(dir, "some_file"), "w") do |io|
        assert_send_type "() -> Integer",
                         io, :write
        assert_send_type "(String) -> Integer",
                         io, :write, "foo"
        assert_send_type "(String, Float) -> Integer",
                         io, :write, "foo", 1.5
      end
    end
  end

  def test_close_on_exec
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '() -> bool',
                       io, :close_on_exec?
      assert_send_type '(::Integer) -> untyped',
                       io, :close_on_exec=, 42
      assert_send_type '() -> bool',
                       io, :close_on_exec?
      assert_send_type '(nil) -> nil',
                       io, :close_on_exec=, nil
      assert_send_type '() -> bool',
                       io, :close_on_exec?
    end
  end

  def test_sync
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '() -> bool',
                       io, :sync
      assert_send_type '(::Integer) -> ::Integer',
                       io, :sync=, 42
      assert_send_type '() -> bool',
                       io, :sync
      assert_send_type '(nil) -> nil',
                       io, :sync=, nil
      assert_send_type '() -> bool',
                       io, :sync
    end
  end

  def test_lineno=
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(Integer) -> Integer',
                       io, :lineno=, 2
      assert_send_type '(ToInt) -> ToInt',
                       io, :lineno=, ToInt.new(3)
      assert_send_type '(Float) -> Float',
                       io, :lineno=, 1.5
    end
  end

  def test_gets
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '() -> String',
                       io, :gets
      assert_send_type '(String) -> String',
                       io, :gets, ""
      assert_send_type '(Integer) -> String',
                       io, :gets, 10
      assert_send_type '(chomp: bool) -> String',
                       io, :gets, chomp: true

      assert_send_type '(Integer, chomp: bool) -> String',
                       io, :gets, 42, chomp: true
      assert_send_type '(String, Integer, chomp: bool) -> String',
                       io, :gets, "", 42, chomp: true
      assert_send_type '(String, chomp: bool) -> String',
                       io, :gets, "", chomp: true

      assert_send_type '(nil) -> String',
                       io, :gets, nil
      assert_send_type '(nil, chomp: bool) -> nil',
                       io, :gets, nil, chomp: true
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(String, nil) -> String',
                       io, :gets, "\n", nil
      assert_send_type '(nil, nil) -> String',
                       io, :gets, nil, nil
    end
  end

  def test_readlines
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '() -> Array[String]',
                       io, :readlines

      assert_send_type '(String, Integer) -> Array[String]',
                       io, :readlines, "\n", 100

      assert_send_type '(chomp: bool) -> Array[String]',
                       io, :readlines, chomp: true

      assert_send_type '(String, Integer, chomp: bool) -> Array[String]',
                       io, :readlines, "\n", 100, chomp: true
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(nil) -> Array[String]',
                       io, :readlines, nil
      io.rewind
      assert_send_type '(nil, Integer) -> Array[String]',
                       io, :readlines, nil, 100
      io.rewind
      assert_send_type '(String, nil) -> Array[String]',
                       io, :readlines, "\n", nil
      io.rewind
      assert_send_type '(ToStr) -> Array[String]',
                       io, :readlines, ToStr.new("\n")
      io.rewind
      assert_send_type '(Integer) -> Array[String]',
                       io, :readlines, 100
      io.rewind
      assert_send_type '(ToInt) -> Array[String]',
                       io, :readlines, ToInt.new(100)
      io.rewind
      assert_send_type '(Integer, chomp: bool) -> Array[String]',
                       io, :readlines, 100, chomp: true
    end
  end

  def test_readline
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '() -> String',
                       io, :readline

      assert_send_type '(String, Integer) -> String',
                       io, :readline, "\n", 100

      assert_send_type '(chomp: bool) -> String',
                       io, :readline, chomp: true

      assert_send_type '(String, Integer, chomp: bool) -> String',
                       io, :readline, "\n", 100, chomp: true
    end

    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(nil, Integer) -> String',
                       io, :readline, nil, 100
      assert_send_type '(String, nil) -> String',
                       io, :readline, "\n", nil
      assert_send_type '(ToStr) -> String',
                       io, :readline, ToStr.new("\n")
      assert_send_type '(Integer) -> String',
                       io, :readline, 100
      assert_send_type '(ToInt) -> String',
                       io, :readline, ToInt.new(100)
      assert_send_type '(Integer, chomp: bool) -> String',
                       io, :readline, 100, chomp: true
      assert_send_type '(nil) -> String',
                       io, :readline, nil
    end
  end

  def test_ungetc
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(String) -> nil',
                       io, :ungetc, "a"
      assert_send_type '(ToStr) -> nil',
                       io, :ungetc, ToStr.new("a")
      assert_send_type '(Integer) -> nil',
                       io, :ungetc, 0x41
    end
  end

  def test_set_encoding
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(nil) -> IO',
                       io, :set_encoding, nil
      assert_send_type '(String) -> IO',
                       io, :set_encoding, "UTF-8:EUC-JP"
      assert_send_type '(Encoding, nil) -> IO',
                       io, :set_encoding, Encoding::UTF_8, nil
      assert_send_type '(String, String, invalid: :replace, undef: :replace, replace: String) -> IO',
                       io, :set_encoding, "UTF-8", "EUC-JP", invalid: :replace, undef: :replace, replace: "?"
      assert_send_type '(String, newline: :universal) -> IO',
                       io, :set_encoding, "UTF-8:EUC-JP", newline: :universal
      assert_send_type '(ToStr, ToStr) -> IO',
                       io, :set_encoding, ToStr.new("UTF-8"), ToStr.new("EUC-JP")
    end
  end

  def test_seek
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(Integer) -> Integer',
                       io, :seek, 0
      assert_send_type '(Integer, Integer) -> Integer',
                       io, :seek, 0, IO::SEEK_SET
      %i[SET CUR END].each do |whence|
        assert_send_type "(Integer, :#{whence}) -> Integer",
                         io, :seek, 0, whence
      end
      with_int(0) do |offset|
        assert_send_type '(int, int) -> Integer',
                         io, :seek, offset, ToInt.new(IO::SEEK_SET)
      end
    end
  end

  def test_sysseek
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(Integer) -> Integer',
                       io, :sysseek, 0
      assert_send_type '(Integer, Integer) -> Integer',
                       io, :sysseek, 0, IO::SEEK_SET
      %i[SET CUR END].each do |whence|
        assert_send_type "(Integer, :#{whence}) -> Integer",
                         io, :sysseek, 0, whence
      end
      with_int(0) do |offset|
        assert_send_type '(int, int) -> Integer',
                         io, :sysseek, offset, ToInt.new(IO::SEEK_SET)
      end
    end
  end

  def test_fcntl
    require "fcntl"

    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(Integer) -> Integer',
                       io, :fcntl, Fcntl::F_GETFD
      assert_send_type '(Integer, Integer) -> Integer',
                       io, :fcntl, Fcntl::F_GETFD, 0
    end
  end

  def test_ungetbyte
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type '(String) -> nil',
                       io, :ungetbyte, "a"
      assert_send_type '(Integer) -> nil',
                       io, :ungetbyte, 0x41
      assert_send_type '(nil) -> nil',
                       io, :ungetbyte, nil
      assert_send_type '(ToStr) -> nil',
                       io, :ungetbyte, ToStr.new("a")
    end
  end

  def test_pwrite
    Dir.mktmpdir do |dir|
      File.open(File.join(dir, "io-pwrite"), "w") do |io|
        with_int(0) do |offset|
          assert_send_type "(String, int) -> Integer",
                          io, :pwrite, "hello", offset
        end
      end
    end
  rescue NotImplementedError
    omit "Not implemented"
  end

  def test_pread
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      with_int(10) do |maxlen|
        with_int(0) do |offset|
          assert_send_type(
            "(int, int) -> String",
            io, :pread, maxlen, offset
          )
          assert_send_type(
            "(int, int, nil) -> String",
            io, :pread, maxlen, offset, nil
          )
          with_string(+"buffer") do |buffer|
            assert_send_type(
              "(int, int, string) -> String",
              io, :pread, maxlen, offset, buffer
            )
          end
        end
      end
    end
  rescue NotImplementedError
    omit "Not implemented"
  end

  def test_pos_assign
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      with_int(0) do |pos|
        assert_send_type "(int) -> void",
                         io, :pos=, pos
      end
    end
  end

  def test_printf
    Dir.mktmpdir do |dir|
      File.open(File.join(dir, "printf"), "w") do |io|
        assert_send_type "(ToStr, String) -> nil",
                         io, :printf, ToStr.new("%s"), "hello"
      end
    end
  end

  def test_reopen
    Dir.mktmpdir do |dir|
      path = File.join(dir, "reopen")
      File.write(path, "hello")
      File.open(IO::NULL) do |io|
        assert_send_type "(Pathname, ToStr) -> IO",
                         io, :reopen, Pathname(path), ToStr.new("r")
        assert_send_type "(String, Integer) -> IO",
                         io, :reopen, path, File::RDONLY
        assert_send_type "(String, nil) -> IO",
                         io, :reopen, path, nil
        assert_send_type "(String, String, external_encoding: String, internal_encoding: Encoding, binmode: bool) -> IO",
                         io, :reopen, path, "r", external_encoding: "UTF-8", internal_encoding: Encoding::UTF_8, binmode: false
        assert_send_type "(String, mode: String, encoding: String, textmode: bool, autoclose: bool) -> IO",
                         io, :reopen, path, mode: "r", encoding: "UTF-8", textmode: true, autoclose: true
        assert_send_type "(String, mode: Integer, flags: Integer) -> IO",
                         io, :reopen, path, mode: File::RDONLY, flags: File::RDONLY
      end
      File.open(IO::NULL) do |io|
        File.open(path) do |other|
          assert_send_type "(File) -> IO",
                           io, :reopen, other
        end
      end
    end
  end

  def test_sysread_implicit_conversions
    IO.open(IO.sysopen(File.expand_path(__FILE__))) do |io|
      assert_send_type "(ToInt, ToStr) -> String",
                       io, :sysread, ToInt.new(4), ToStr.new(+"")
    end
  end
end

class IOWaitTest < Test::Unit::TestCase
  include TestHelper

  testing "::IO"

  def test_wait_readable
    if_ruby "3.0.0"..."3.2.0" do
      IO.pipe.tap do |r, w|
        w.write("hello")

        assert_send_type(
          "() -> IO",
          r, :wait_readable
        )
      end

      IO.pipe.tap do |r, w|
        assert_send_type(
          "(Integer) -> nil",
          r, :wait_readable, 1
        )
      end
    end
  end

  def test_wait_priority
    IO.pipe do |r, w|
      assert_send_type(
        "(Integer) -> nil",
        r, :wait_priority, 0
      )

      r.ungetc("a")
      assert_send_type(
        "() -> true",
        r, :wait_priority
      )
    end
  end

  def test_wait_writable
    if_ruby "3.0.0"..."3.2.0" do
      IO.pipe.tap do |r, w|
        assert_send_type(
          "() -> IO",
          w, :wait_writable
        )
      end

      IO.pipe.tap do |r, w|
        assert_send_type(
          "(Integer) -> IO",
          w, :wait_writable, 1
        )
      end
    end
  end

  def test_wait
    if_ruby "3.0.0"..."3.2.0", skip: false do
      IO.pipe.tap do |r, w|
        w.write("hello")

        assert_send_type(
          "(Integer) -> IO",
          r, :wait, IO::READABLE
        )
      end

      IO.pipe.tap do |r, w|
        w.write("hello")

        assert_send_type(
          "(Integer, Float) -> IO",
          w, :wait, IO::WRITABLE, 0.1
        )
      end
    end

    IO.pipe.tap do |r, w|
      w.write("hello")

      assert_send_type(
        "(Float, :read, :w, :readable_writable) -> IO",
        r, :wait, 0.1, :read, :w, :readable_writable
      )
    end
  end

  def test_set_encoding_by_bom
    open(IO::NULL, 'rb') do |f|
      assert_send_type(
        "() -> nil",
        f, :set_encoding_by_bom
      )
    end

    file = Tempfile.new('test_set_encoding_by_bom')
    file.write("\u{FEFF}abc")
    file.close
    open(file.path, 'rb') do |f|
      assert_send_type(
        "() -> Encoding",
        f, :set_encoding_by_bom
      )
    end
  end

  def test_fcntl
    IO.pipe do |r, _w|
      assert_send_type(
        "(Integer) -> Integer",
        r, :fcntl, Fcntl::F_GETFL
      )
      assert_send_type(
        "(Integer, nil) -> Integer",
        r, :fcntl, Fcntl::F_GETFL, nil
      )
      assert_send_type(
        "(Integer, Integer) -> Integer",
        r, :fcntl, Fcntl::F_GETFL, 0
      )
      assert_send_type(
        "(Integer, true) -> Integer",
        r, :fcntl, Fcntl::F_SETFD, true
      )
      assert_send_type(
        "(Integer, false) -> Integer",
        r, :fcntl, Fcntl::F_SETFD, false
      )
    end
  end
end
