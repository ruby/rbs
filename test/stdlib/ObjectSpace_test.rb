require_relative "test_helper"
require 'objspace'

class ObjectSpaceTest < Test::Unit::TestCase
  include TestHelper

  library "objspace"
  testing "singleton(::ObjectSpace)"

  def test_count_objects
    assert_send_type "() -> Hash[Symbol, Integer]",
                     ObjectSpace, :count_objects
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
                     ObjectSpace, :count_objects, {}
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
                     ObjectSpace, :count_objects, { TOTAL: 0 }
  end

  def test_define_finalizer
    assert_send_type "(top, ^(Integer) -> void) -> [Integer, Proc]",
                     ObjectSpace, :define_finalizer, +"abc", ->(id) { "id: #{id}" }
    assert_send_type "(top) { (Integer) -> void } -> [Integer, Proc]",
                     ObjectSpace, :define_finalizer, +"abc" do |id| "id: #{id}" end

    finalizer = Class.new { def call(id) = nil }.new
    assert_send_type "(top, ObjectSpace::_Finalizer) -> [Integer, ObjectSpace::_Finalizer]",
                     ObjectSpace, :define_finalizer, +"abc", finalizer
    assert_send_type "(top, Method) -> [Integer, Method]",
                     ObjectSpace, :define_finalizer, +"abc", finalizer.method(:call)
  end

  def test_each_object
    klass = Class.new
    klass.new

    # NOTE: Commented out because they're too slow.
    # assert_send_type "() -> Enumerator[top, Integer]",
    #                  ObjectSpace, :each_object
    # assert_send_type "() { (top) -> void } -> Integer",
    #                  ObjectSpace, :each_object do |obj| obj.to_s end

    assert_send_type "(Module) -> Enumerator[top, Integer]",
                     ObjectSpace, :each_object, klass
    assert_send_type "(Module) { (top) -> void } -> Integer",
                     ObjectSpace, :each_object, klass do |obj| obj.to_s end
  end

  def test_garbage_collect
    assert_send_type "() -> void",
                     ObjectSpace, :garbage_collect
    assert_send_type "(full_mark: bool, immediate_mark: bool, immediate_sweep: bool) -> void",
                     ObjectSpace, :garbage_collect, full_mark: false, immediate_mark: false, immediate_sweep: false

    if_ruby("4.1"..) do
      assert_send_type "(global: bool) -> void",
                       ObjectSpace, :garbage_collect, global: false
    end
  end

  def test_undefine_finalizer
    assert_send_type "(String) -> String",
                     ObjectSpace, :undefine_finalizer, +"abc"
    assert_send_type "(Array[untyped]) -> Array[untyped]",
                     ObjectSpace, :undefine_finalizer, []
  end

  def test_allocation_class_path
    ObjectSpace::trace_object_allocations do
      assert_send_type "(untyped) -> String",
        ObjectSpace, :allocation_class_path, "abc"
    end
  end

  def test_allocation_untraced
    obj = Object.new
    assert_send_type "(untyped) -> nil",
      ObjectSpace, :allocation_class_path, obj
    assert_send_type "(untyped) -> nil",
      ObjectSpace, :allocation_method_id, obj
    assert_send_type "(untyped) -> nil",
      ObjectSpace, :allocation_sourcefile, obj
    assert_send_type "(untyped) -> nil",
      ObjectSpace, :allocation_sourceline, obj
  end

  def test_allocation_generation
    ObjectSpace::trace_object_allocations do
      assert_send_type "(untyped) -> Integer",
        ObjectSpace, :allocation_generation, Object.new
      assert_send_type "(untyped) -> nil",
        ObjectSpace, :allocation_generation, nil
    end
  end

  def test_allocation_method_id
    ObjectSpace::trace_object_allocations do
      assert_send_type "(untyped) -> Symbol",
        ObjectSpace, :allocation_method_id, Object.new
    end
  end

  def test_allocation_sourcefile
    ObjectSpace::trace_object_allocations do
      assert_send_type "(untyped) -> String",
        ObjectSpace, :allocation_sourcefile, Object.new
    end
  end

  def test_allocation_sourceline
    ObjectSpace::trace_object_allocations do
      assert_send_type "(untyped) -> Integer",
        ObjectSpace, :allocation_sourceline, Object.new
    end
  end

  def test_count_imemo_objects
    assert_send_type "() -> Hash[Symbol, Integer]",
      ObjectSpace, :count_imemo_objects
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
      ObjectSpace, :count_imemo_objects, {}
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
      ObjectSpace, :count_imemo_objects, { TOTAL: 0 }
  end

  def test_count_objects_size
    assert_send_type "() -> Hash[Symbol, Integer]",
      ObjectSpace, :count_objects_size
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
      ObjectSpace, :count_objects_size, {}
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
      ObjectSpace, :count_objects_size, { TOTAL: 0 }
  end

  def test_count_symbols
    assert_send_type "() -> Hash[Symbol, Integer]",
      ObjectSpace, :count_symbols
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
      ObjectSpace, :count_symbols, {}
    assert_send_type "(Hash[Symbol, Integer]) -> Hash[Symbol, Integer]",
      ObjectSpace, :count_symbols, { TOTAL: 0 }
  end

  def test_count_tdata_objects
    assert_send_type "() -> Hash[untyped, Integer]",
      ObjectSpace, :count_tdata_objects
    assert_send_type "(Hash[untyped, Integer]) -> Hash[untyped, Integer]",
      ObjectSpace, :count_tdata_objects, {}
    assert_send_type "(Hash[untyped, Integer]) -> Hash[untyped, Integer]",
      ObjectSpace, :count_tdata_objects, { TOTAL: 0 }
  end

  def test_dump
    assert_send_type "(untyped obj, ?output: Symbol) -> String",
      ObjectSpace, :dump, Object.new
    assert_send_type "(untyped obj, ?output: Symbol) -> File",
      ObjectSpace, :dump, Object.new, output: :file
    assert_send_type "(untyped obj, ?output: Symbol) -> nil",
      ObjectSpace, :dump, Object.new, output: :stdout
  end

  def test_dump_io
    File.open(IO::NULL, "w") do |io|
      assert_send_type "(untyped obj, output: File) -> File",
        ObjectSpace, :dump, Object.new, output: io
      assert_send_type "(output: File, since: Integer, shapes: bool) -> File",
        ObjectSpace, :dump_all, output: io, since: GC.count, shapes: false
    end
    assert_send_type "(untyped obj, output: nil) -> File",
      ObjectSpace, :dump, Object.new, output: nil
  end

  def test_dump_shapes
    since = RubyVM.stat(:next_shape_id)
    assert_send_type "(output: :string, since: Integer) -> String",
      ObjectSpace, :dump_shapes, output: :string, since: since
    assert_send_type "(since: Integer) -> File",
      ObjectSpace, :dump_shapes, since: since
    assert_send_type "(output: :file, since: Integer) -> File",
      ObjectSpace, :dump_shapes, output: :file, since: since
    assert_send_type "(output: nil, since: nil) -> File",
      ObjectSpace, :dump_shapes, output: nil, since: nil
    assert_send_type "(output: :stdout, since: Integer) -> nil",
      ObjectSpace, :dump_shapes, output: :stdout, since: since
    File.open(IO::NULL, "w") do |io|
      assert_send_type "(output: File, since: Integer) -> File",
        ObjectSpace, :dump_shapes, output: io, since: since
    end
  end

  def test_dump_all
    # NOTE: Commented out because they're too slow with ruby 2.7
    # because dump_all in 2.7 doesn't have since params to control the number of objects
    #assert_send_type "(?output: Symbol, ?full: bool,  ?since: (Integer|nil)) -> File",
      #ObjectSpace, :dump_all
    #assert_send_type "(?output: Symbol, ?full: bool,  ?since: (Integer|nil)) -> String",
      #ObjectSpace, :dump_all, output: :string
    #assert_send_type "(?output: Symbol, ?full: bool,  ?since: (Integer|nil)) -> nil",
      #ObjectSpace, :dump_all, output: :stdout

    since = GC.count
    assert_send_type "(output: Symbol, since: Integer, shapes: bool) -> String",
      ObjectSpace, :dump_all, output: :string, since: since, shapes: false
    assert_send_type "(output: Symbol, since: Integer, shapes: Integer) -> String",
      ObjectSpace, :dump_all, output: :string, since: since, shapes: RubyVM.stat(:next_shape_id)
  end

  def test_internal_class_of
    assert_send_type "(String) -> singleton(String)",
      ObjectSpace, :internal_class_of, "dummy"
  end

  def test_internal_class_of_internal_object
    wrapper = ObjectSpace.internal_super_of(String)
    omit "no internal object" unless wrapper.is_a?(ObjectSpace::InternalObjectWrapper)

    assert_send_type "(ObjectSpace::InternalObjectWrapper) -> (Module | ObjectSpace::InternalObjectWrapper | nil)",
      ObjectSpace, :internal_class_of, wrapper
  end

  def test_internal_super_of
    assert_send_type "(singleton(String)) -> untyped",
      ObjectSpace, :internal_super_of, String
  end

  def test_memsize_of
    assert_send_type "(untyped) -> Integer",
      ObjectSpace, :memsize_of, "dummy"
  end

  def test_memsize_of_all
    assert_send_type "() -> Integer",
      ObjectSpace, :memsize_of_all

    assert_send_type "(Class) -> Integer",
      ObjectSpace, :memsize_of_all, Symbol
  end

  def test_reachable_objects_from
    assert_send_type "(untyped) -> Array[untyped]",
      ObjectSpace, :reachable_objects_from, "dummy"
    assert_send_type "(untyped) -> Array[untyped]",
      ObjectSpace, :reachable_objects_from, ["dummy", "dummy2"]
    assert_send_type "(untyped) -> nil",
      ObjectSpace, :reachable_objects_from, nil
  end

  def test_reachable_objects_from_root
    assert_send_type "() -> Hash[String, untyped]",
      ObjectSpace, :reachable_objects_from_root
  end

  def test_trace_object_allocations
    assert_send_type "() { (untyped) -> untyped } -> untyped",
      ObjectSpace, :trace_object_allocations do Object.new end
  end

  def test_trace_object_allocations_block_value
    assert_send_type "() { (nil) -> Integer } -> Integer",
      ObjectSpace, :trace_object_allocations do 1 end
  end

  def test_trace_object_allocations_clear
    assert_send_type "() -> void",
      ObjectSpace, :trace_object_allocations_clear
  end

  def test_trace_object_allocations_debug_start
    assert_send_type "() -> void",
      ObjectSpace, :trace_object_allocations_debug_start
  ensure
    ObjectSpace.trace_object_allocations_stop
  end

  def test_trace_object_allocations_start
    assert_send_type "() -> void",
      ObjectSpace, :trace_object_allocations_start
  ensure
    ObjectSpace.trace_object_allocations_stop
  end

  def test_trace_object_allocations_stop
    assert_send_type "() -> void",
      ObjectSpace, :trace_object_allocations_stop
  end
end

class ObjectSpaceInternalObjectWrapperTest < Test::Unit::TestCase
  include TestHelper

  library "objspace"
  testing "::ObjectSpace::InternalObjectWrapper"

  def wrapper
    wrapper = ObjectSpace.internal_super_of(String)
    omit "no internal object" unless wrapper.is_a?(ObjectSpace::InternalObjectWrapper)
    wrapper
  end

  def test_inspect
    assert_send_type "() -> String",
      wrapper, :inspect
  end

  def test_internal_object_id
    assert_send_type "() -> Integer",
      wrapper, :internal_object_id
  end

  def test_type
    assert_send_type "() -> Symbol",
      wrapper, :type
  end
end
