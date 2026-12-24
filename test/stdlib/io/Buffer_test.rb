require_relative "../test_helper"

class IO_Buffer_SingletonTest < Test::Unit::TestCase
  include TestHelper
  testing "singleton(::IO::Buffer)"

  def test_for
    with_string "Hello world" do |source|
      assert_send_type(
        "(string) -> IO::Buffer::Storage",
        IO::Buffer, :for, source
      )

      assert_send_type(
        "(string) { (IO::Buffer::Storage) -> Integer } -> Integer",
        IO::Buffer, :for, source
      ) { 42 }

      assert_send_type(
        "(string) { (IO::Buffer::Storage) -> String } -> String",
        IO::Buffer, :for, source
      ) { "result" }
    end
  end

  def test_map
    tmpdir = Dir.mktmpdir
    path = File.join(tmpdir, "foo")
    File.write(path, "Hello World")

    assert_send_type(
      "(File, nil, Integer, Integer) -> IO::Buffer::Storage",
      IO::Buffer, :map, File.open(path), nil, 0, IO::Buffer::READONLY
    )
  end

  def test_new
    assert_send_type(
      "() -> IO::Buffer::Storage",
      IO::Buffer, :new
    )

    assert_send_type(
      "(Integer, Integer) -> IO::Buffer::Storage",
      IO::Buffer, :new, 10, IO::Buffer::INTERNAL
    )
  end

  def test_constants
    assert_const_type "Integer", "IO::Buffer::MAP_ALIGNMENT"
    assert_const_type "Integer", "IO::Buffer::VERSION"
  end

  def test_size_of
    assert_send_type(
      "(Symbol) -> Integer",
      IO::Buffer, :size_of, :u32
    )

    assert_send_type(
      "(Array[Symbol]) -> Integer",
      IO::Buffer, :size_of, [:U8, :f32, :U128]
    )
  end

  def test_string
    with_int 10 do |int|
      assert_send_type(
        "(int) { (IO::Buffer::Storage) -> nil } -> String",
        IO::Buffer, :string, int
      ) { nil }
    end
  end
end

class IO_Buffer_InstanceTest < Test::Unit::TestCase
  include TestHelper
  testing "::IO::Buffer"

  def test_bitwise_operators
    buffer = IO::Buffer.for("test")
    mask = IO::Buffer.for("\xFF\x00")

    [:&, :|, :^].each do |operator|
      assert_send_type(
        "(IO::Buffer) -> IO::Buffer::Storage",
        buffer, operator, mask
      )
    end

    assert_send_type(
      "() -> IO::Buffer::Storage",
      buffer, :~
    )
  end

  def test_bitwise_mutation
    mask = IO::Buffer.for("\xFF\x00")

    [:and!, :or!, :xor!].each do |operator|
      assert_send_type(
        "(IO::Buffer) -> IO::Buffer",
        IO::Buffer.new(4), operator, mask
      )
    end

    assert_send_type(
      "() -> IO::Buffer",
      IO::Buffer.new(4), :not!
    )
  end

  def test_spaceship
    buf1 = IO::Buffer.for("")
    buf2 = IO::Buffer.for("test")

    assert_send_type(
      "(IO::Buffer) -> Integer",
      buf1, :<=>, buf2
    )

    assert_send_type(
      "(IO::Buffer) -> Integer",
      buf1, :<=>, buf1
    )
  end

  def test_eq
    buf = IO::Buffer.for("test")

    assert_send_type(
      "(IO::Buffer) -> bool",
      buf, :==, IO::Buffer.for("test")
    )
    assert_send_type(
      "(String) -> bool",
      buf, :==, "test"
    )
  end

  def test_advance
    assert_send_type(
      "(Integer) -> IO::Buffer::Storage",
      IO::Buffer.for("test"), :advance, 1
    )
    assert_send_type(
      "(Integer) -> IO::Buffer::Slice",
      IO::Buffer.new(4).slice, :advance, 1
    )
  end

  def test_bit_count
    buf = IO::Buffer.for("\xFF\x00\x0F")

    assert_send_type(
      "() -> Integer",
      buf, :bit_count
    )
    assert_send_type(
      "(Integer) -> Integer",
      buf, :bit_count, 1
    )
    assert_send_type(
      "(Integer, Integer) -> Integer",
      buf, :bit_count, 1, 2
    )
    assert_send_type(
      "(nil, Integer) -> Integer",
      buf, :bit_count, nil, 2
    )
    assert_send_type(
      "(Integer, nil) -> Integer",
      buf, :bit_count, 1, nil
    )
  end

  def test_clear
    buf = IO::Buffer.new

    assert_send_type(
      "() -> IO::Buffer",
      buf, :clear
    )
    assert_send_type(
      "(Integer, Integer, Integer) -> IO::Buffer",
      buf, :clear, 2, 1, 2
    )
    assert_send_type(
      "(Integer, nil, Integer) -> IO::Buffer",
      buf, :clear, 2, nil, 2
    )
    assert_send_type(
      "(Integer, Integer, nil) -> IO::Buffer",
      buf, :clear, 2, 1, nil
    )
  end

  def test_copy
    buf = IO::Buffer.new
    src = IO::Buffer.for("srcsrcsrc")

    assert_send_type(
      "(IO::Buffer) -> Integer",
      buf, :copy, src
    )
    assert_send_type(
      "(IO::Buffer, Integer, Integer, Integer) -> Integer",
      buf, :copy, src, 1, 2, 3
    )
  end

  def test_each
    buf = IO::Buffer.new(2)
    buf.set_string("ab")

    assert_send_type(
      "() -> Enumerator[[Integer, Integer], IO::Buffer]",
      buf, :each
    )
    assert_send_type(
      "(:U8, Integer, Integer) { (Integer, Integer) -> void } -> IO::Buffer",
      buf, :each, :U8, 0, 2
    ) { |_, _| }

    float_buf = IO::Buffer.new(8)
    float_buf.set_values([:F32, :F32], 0, [1.5, 2.5])

    assert_send_type(
      "(:F32) -> Enumerator[[Integer, Float], IO::Buffer]",
      float_buf, :each, :F32
    )
    assert_send_type(
      "(:F32, Integer, Integer) { (Integer, Float) -> void } -> IO::Buffer",
      float_buf, :each, :F32, 0, 2
    ) { |_, _| }
  end

  def test_each_byte
    buf = IO::Buffer.new(3)
    buf.set_string("abc")

    assert_send_type(
      "() -> Enumerator[Integer, IO::Buffer]",
      buf, :each_byte
    )
    assert_send_type(
      "(Integer, Integer) { (Integer) -> void } -> IO::Buffer",
      buf, :each_byte, 1, 2
    ) { |_| }
  end

  def test_empty?
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "() -> bool",
      buf, :empty?
    )
  end

  def test_get_string
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "() -> String",
      buf, :get_string
    )
    assert_send_type(
      "(Integer, Integer, Encoding) -> String",
      buf, :get_string, 1, 2, Encoding::UTF_8
    )
    assert_send_type(
      "(nil, Integer) -> String",
      buf, :get_string, nil, 2
    )
    assert_send_type(
      "(Integer, nil) -> String",
      buf, :get_string, 1, nil
    )
  end

  def test_get_value
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "(Symbol, Integer) -> Integer",
      buf, :get_value, :u16, 1
    )
    assert_send_type(
      "(Symbol, Integer) -> Float",
      buf, :get_value, :F64, 1
    )
  end

  def test_get_values
    buf = IO::Buffer.new(16)
    buf.set_values([:U8, :F32, :U16], 0, [1, 2.5, 3])

    assert_send_type(
      "(Array[Symbol], Integer) -> Array[Integer | Float]",
      buf, :get_values, [:U8, :F32, :U16], 0
    )

    buf.set_value(:U128, 0, 3)
    assert_send_type(
      "(Array[Symbol], Integer) -> Array[Integer]",
      buf, :get_values, [:U128], 0
    )

    buf.set_values([:F32, :F64], 0, [1.5, 2.5])
    assert_send_type(
      "(Array[Symbol], Integer) -> Array[Float]",
      buf, :get_values, [:F32, :F64], 0
    )
  end

  def test_hexdump
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "() -> String",
      buf, :hexdump
    )
    assert_send_type(
      "(Integer, Integer) -> String",
      buf, :hexdump, 6, 5
    )
    assert_send_type(
      "(nil, nil) -> String",
      buf, :hexdump, nil, nil
    )
    assert_send_type(
      "(Integer, Integer, Integer) -> String",
      buf, :hexdump, 0, 11, 8
    )
  end

  def test_inspect
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "() -> String",
      buf, :inspect
    )
  end

  def test_locked
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "() { (IO::Buffer) -> String } -> String",
      buf, :locked
    ) do "hello" end
  end

  def test_locked?
    assert_send_type(
      "() -> bool",
      IO::Buffer.for(""), :locked?
    )
  end

  def test_null?
    assert_send_type(
      "() -> bool",
      IO::Buffer.for(""), :null?
    )
  end

  def test_readonly?
    assert_send_type(
      "() -> bool",
      IO::Buffer.for(""), :readonly?
    )
  end

  def test_set_string
    buf = IO::Buffer.new(16)

    with_string "test" do |source|
      assert_send_type(
        "(string) -> Integer",
        buf, :set_string, source
      )
      assert_send_type(
        "(string, Integer) -> Integer",
        buf, :set_string, source, 1
      )
      assert_send_type(
        "(string, Integer, Integer) -> Integer",
        buf, :set_string, source, 1, 2
      )
      assert_send_type(
        "(string, Integer, Integer, Integer) -> Integer",
        buf, :set_string, source, 1, 2, 1
      )
      assert_send_type(
        "(string, Integer, nil) -> Integer",
        buf, :set_string, source, 1, nil
      )
      assert_send_type(
        "(string, Integer, nil, Integer) -> Integer",
        buf, :set_string, source, 1, nil, 1
      )
    end
  end

  def test_set_value
    buf = IO::Buffer.new(30)

    assert_send_type(
      "(Symbol, Integer, Integer) -> Integer",
      buf, :set_value, :U16, 0, 123
    )
  end

  def test_set_values
    buf = IO::Buffer.new(16)

    assert_send_type(
      "(Array[Symbol], Integer, Array[Integer | Float]) -> Integer",
      buf, :set_values, [:U8, :F32, :U16], 0, [1, 2.5, 3]
    )

    assert_send_type(
      "(Array[Symbol], Integer, Array[Integer]) -> Integer",
      buf, :set_values, [:U128], 0, [3]
    )
  end

  def test_size
    assert_send_type(
      "() -> Integer",
      IO::Buffer.for(""), :size
    )
  end

  def test_slice
    buf = IO::Buffer.new(30)

    assert_send_type(
      "() -> IO::Buffer::Slice",
      buf, :slice
    )
    assert_send_type(
      "(Integer) -> IO::Buffer::Slice",
      buf, :slice, 1
    )
    assert_send_type(
      "(Integer, Integer) -> IO::Buffer::Slice",
      buf, :slice, 0, 5
    )
    assert_send_type(
      "(nil) -> IO::Buffer::Slice",
      buf, :slice, nil
    )
    assert_send_type(
      "(nil, Integer) -> IO::Buffer::Slice",
      buf, :slice, nil, 5
    )
    assert_send_type(
      "(Integer, nil) -> IO::Buffer::Slice",
      buf, :slice, 1, nil
    )
    assert_send_type(
      "(nil, nil) -> IO::Buffer::Slice",
      buf, :slice, nil, nil
    )
  end

  def test_source
    buf = IO::Buffer.new(4)

    assert_send_type(
      "() -> nil",
      buf, :source
    )
    assert_send_type(
      "() -> IO::Buffer::Storage",
      buf.slice, :source
    )
    assert_send_type(
      "() -> String",
      IO::Buffer.for("test"), :source
    )
  end

  def test_to_s
    assert_send_type(
      "() -> String",
      IO::Buffer.for(""), :to_s
    )
  end

  def test_valid?
    assert_send_type(
      "() -> bool",
      IO::Buffer.for(""), :valid?
    )
  end

  def test_values
    buf = IO::Buffer.for("abcd")

    assert_send_type(
      "() -> Array[Integer]",
      buf, :values
    )
    assert_send_type(
      "(:U8, Integer, Integer) -> Array[Integer]",
      buf, :values, :U8, 1, 2
    )

    float_buf = IO::Buffer.new(8)
    float_buf.set_values([:F32, :F32], 0, [1.5, 2.5])
    assert_send_type(
      "(:F32, Integer, Integer) -> Array[Float]",
      float_buf, :values, :F32, 0, 2
    )
  end

  def test_read
    IO.pipe do |reader, writer|
      writer.close

      with_io reader do |io|
        buffer = IO::Buffer.new(4)

        assert_send_type("(io) -> Integer", buffer, :read, io)
        assert_send_type("(io, Integer) -> Integer", buffer, :read, io, 2)
        assert_send_type("(io, nil) -> Integer", buffer, :read, io, nil)
        assert_send_type("(io, Integer, Integer) -> Integer", buffer, :read, io, 2, 1)
        assert_send_type("(io, nil, Integer) -> Integer", buffer, :read, io, nil, 1)
        assert_send_type("(io, Integer, nil) -> Integer", buffer, :read, io, 2, nil)
        assert_send_type("(io, nil, nil) -> Integer", buffer, :read, io, nil, nil)
      end
    end
  end

  def test_pread
    IO.pipe do |reader, writer|
      with_io reader do |io|
        buffer = IO::Buffer.new(4)

        assert_send_type("(io, Integer) -> Integer", buffer, :pread, io, 1)
        assert_send_type("(io, Integer, Integer) -> Integer", buffer, :pread, io, 1, 2)
        assert_send_type("(io, Integer, nil) -> Integer", buffer, :pread, io, 1, nil)
        assert_send_type("(io, Integer, Integer, Integer) -> Integer", buffer, :pread, io, 1, 2, 1)
        assert_send_type("(io, Integer, nil, Integer) -> Integer", buffer, :pread, io, 1, nil, 1)
        assert_send_type("(io, Integer, Integer, nil) -> Integer", buffer, :pread, io, 1, 2, nil)
        assert_send_type("(io, Integer, nil, nil) -> Integer", buffer, :pread, io, 1, nil, nil)
      end
    end
  end

  def test_write
    IO.pipe do |reader, writer|
      with_io writer do |io|
        buffer = IO::Buffer.for("data")

        assert_send_type("(io) -> Integer", buffer, :write, io)
        assert_send_type("(io, Integer) -> Integer", buffer, :write, io, 2)
        assert_send_type("(io, nil) -> Integer", buffer, :write, io, nil)
        assert_send_type("(io, Integer, Integer) -> Integer", buffer, :write, io, 2, 1)
        assert_send_type("(io, nil, Integer) -> Integer", buffer, :write, io, nil, 1)
        assert_send_type("(io, Integer, nil) -> Integer", buffer, :write, io, 2, nil)
        assert_send_type("(io, nil, nil) -> Integer", buffer, :write, io, nil, nil)
      end
    end
  end

  def test_pwrite
    IO.pipe do |reader, writer|
      with_io writer do |io|
        buffer = IO::Buffer.for("data")

        assert_send_type("(io, Integer) -> Integer", buffer, :pwrite, io, 1)
        assert_send_type("(io, Integer, Integer) -> Integer", buffer, :pwrite, io, 1, 2)
        assert_send_type("(io, Integer, nil) -> Integer", buffer, :pwrite, io, 1, nil)
        assert_send_type("(io, Integer, Integer, Integer) -> Integer", buffer, :pwrite, io, 1, 2, 1)
        assert_send_type("(io, Integer, nil, Integer) -> Integer", buffer, :pwrite, io, 1, nil, 1)
        assert_send_type("(io, Integer, Integer, nil) -> Integer", buffer, :pwrite, io, 1, 2, nil)
        assert_send_type("(io, Integer, nil, nil) -> Integer", buffer, :pwrite, io, 1, nil, nil)
      end
    end
  end
end

class IO_Buffer_Storage_SingletonTest < Test::Unit::TestCase
  include TestHelper
  testing "singleton(::IO::Buffer::Storage)"

  def test_new
    assert_send_type(
      "() -> IO::Buffer::Storage",
      IO::Buffer::Storage, :new
    )

    assert_send_type(
      "(Integer, Integer) -> IO::Buffer::Storage",
      IO::Buffer::Storage, :new, 10, IO::Buffer::INTERNAL
    )
  end
end

class IO_Buffer_Storage_InstanceTest < Test::Unit::TestCase
  include TestHelper
  testing "::IO::Buffer::Storage"

  def test_external?
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "() -> bool",
      buf, :external?
    )
  end

  def test_free
    buf = IO::Buffer.for("hello world")

    assert_send_type(
      "() -> IO::Buffer::Storage",
      buf, :free
    )
  end

  def test_internal?
    assert_send_type(
      "() -> bool",
      IO::Buffer.for(""), :internal?
    )
  end

  def test_mapped?
    assert_send_type(
      "() -> bool",
      IO::Buffer.for(""), :mapped?
    )
  end

  def test_private?
    assert_send_type(
      "() -> bool",
      IO::Buffer.new(4), :private?
    )
  end

  def test_resize
    buf = IO::Buffer.new

    assert_send_type(
      "(Integer) -> IO::Buffer::Storage",
      buf, :resize, 2
    )
  end

  def test_shared?
    assert_send_type(
      "() -> bool",
      IO::Buffer.new(4), :shared?
    )
  end

  def test_transfer
    assert_send_type(
      "() -> IO::Buffer::Storage",
      IO::Buffer.for(""), :transfer
    )
  end
end

class IO_Buffer_Slice_SingletonTest < Test::Unit::TestCase
  include TestHelper
  testing "singleton(::IO::Buffer::Slice)"

  def test_new
    buf = IO::Buffer.new(8)

    assert_send_type(
      "(IO::Buffer) -> IO::Buffer::Slice",
      IO::Buffer::Slice, :new, buf
    )
    assert_send_type(
      "(IO::Buffer, Integer) -> IO::Buffer::Slice",
      IO::Buffer::Slice, :new, buf, 2
    )
    assert_send_type(
      "(IO::Buffer, Integer, Integer) -> IO::Buffer::Slice",
      IO::Buffer::Slice, :new, buf, 2, 4
    )
  end
end

class IO_Buffer_Slice_InstanceTest < Test::Unit::TestCase
  include TestHelper
  testing "::IO::Buffer::Slice"

  def test_resize
    slice = IO::Buffer.new(8).slice(0, 4)

    assert_send_type(
      "(Integer) -> IO::Buffer::Slice",
      slice, :resize, 2
    )
  end
end
