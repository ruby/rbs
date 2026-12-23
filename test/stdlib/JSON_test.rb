require_relative "test_helper"
require "json"
require "stringio"
require "tempfile"

class JSONSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "singleton(::JSON)"

  class MyHash < Hash
  end

  class MyArray < Array
  end

  class Writer
    attr_reader :buffer

    def initialize
      @buffer = +""
    end

    def write(json)
      @buffer << json
    end

    def flush
    end
  end

  class WritableIO
    def initialize(writer)
      @writer = writer
    end

    def to_io
      @writer
    end
  end

  class ReadableIO
    def initialize(io)
      @io = io
    end

    def to_io
      @io
    end
  end

  class Callable
    def to_proc
      ->(obj) { obj }
    end
  end

  def with_json_file(content = '{"a": [1, 2, NaN]}')
    Tempfile.create(["rbs-json", ".json"]) do |file|
      file.write(content)
      file.close
      yield file.path
    end
  end

  def test_constants
    assert_const_type "Float", "JSON::Infinity"
    assert_const_type "Float", "JSON::MinusInfinity"
    assert_const_type "Float", "JSON::NaN"
    assert_const_type "String", "JSON::VERSION"
    assert_const_type "singleton(JSON::Ext::Generator::State)", "JSON::State"
    assert_const_type "singleton(JSON::Ext::Parser)", "JSON::Parser"
  end

  def test_aref
    assert_send_type "(String) -> untyped",
                     JSON, :[], "[1]"
    assert_send_type "(String, Hash[Symbol, untyped]) -> untyped",
                     JSON, :[], '{"a": 1}', { symbolize_names: true }
    assert_send_type "(Array[Integer], nil) -> untyped",
                     JSON, :[], [1], nil
  end

  def test_dump
    assert_send_type "(Array[Integer]) -> String",
                     JSON, :dump, [1]
    assert_send_type "(Array[Integer], Hash[Symbol, untyped]) -> String",
                     JSON, :dump, [1], { script_safe: true }
    assert_send_type "(Array[Integer], Integer) -> String",
                     JSON, :dump, [1], 10
    assert_send_type "(Array[Integer], nil, nil, Hash[Symbol, untyped]) -> String",
                     JSON, :dump, [1], nil, nil, { script_safe: true }
    assert_send_type "(Array[Integer], StringIO) -> StringIO",
                     JSON, :dump, [1], StringIO.new
    assert_send_type "(Array[Integer], StringIO, Hash[Symbol, untyped]) -> StringIO",
                     JSON, :dump, [1], StringIO.new, { script_safe: true }
    assert_send_type "(Array[Integer], StringIO, Integer) -> StringIO",
                     JSON, :dump, [1], StringIO.new, 10
    assert_send_type "(Array[Integer], JSONSingletonTest::Writer) -> JSONSingletonTest::Writer",
                     JSON, :dump, [1], Writer.new
    assert_send_type "(Array[Integer], JSON::_WritableIO) -> JSON::_Write",
                     JSON, :dump, [1], WritableIO.new(Writer.new)
  end

  def test_generate
    assert_send_type "(Array[Integer]) -> String",
                     JSON, :generate, [1]
    assert_send_type "(Array[Integer], nil) -> String",
                     JSON, :generate, [1], nil
    assert_send_type "(Array[Integer], Hash[Symbol, untyped]) -> String",
                     JSON, :generate, [1], { indent: "  " }
    assert_send_type "(Array[Integer], JSON::State) -> String",
                     JSON, :generate, [1], JSON::State.new
  end

  def test_pretty_generate
    assert_send_type "(Array[Integer]) -> String",
                     JSON, :pretty_generate, [1]
    assert_send_type "(Array[Integer], nil) -> String",
                     JSON, :pretty_generate, [1], nil
    assert_send_type "(Array[Integer], Hash[Symbol, untyped]) -> String",
                     JSON, :pretty_generate, [1], { indent: "    " }
    assert_send_type "(Array[Integer], JSON::State) -> String",
                     JSON, :pretty_generate, [1], JSON::State.new
  end

  def test_generator
    assert_send_type "() -> singleton(JSON::Ext::Generator)",
                     JSON, :generator
  end

  def test_parser
    assert_send_type "() -> singleton(JSON::Ext::Parser)",
                     JSON, :parser
  end

  def test_state
    assert_send_type "() -> singleton(JSON::Ext::Generator::State)",
                     JSON, :state
  end

  def test_parse
    assert_send_type "(String) -> untyped",
                     JSON, :parse, "[1]"
    with_string("[1]") do |source|
      assert_send_type "(string) -> untyped",
                       JSON, :parse, source
    end
    assert_send_type "(String, symbolize_names: bool, max_nesting: Integer, allow_nan: bool) -> untyped",
                     JSON, :parse, '{"a": NaN}', symbolize_names: true, max_nesting: 10, allow_nan: true
    assert_send_type "(String, on_load: ^(untyped) -> untyped) -> untyped",
                     JSON, :parse, "[1]", on_load: ->(obj) { obj }
    assert_send_type "(String, on_load: _ToProc) -> untyped",
                     JSON, :parse, "[1]", on_load: Callable.new
    assert_send_type "(String, on_load: nil, object_class: nil, array_class: nil) -> untyped",
                     JSON, :parse, "[1]", on_load: nil, object_class: nil, array_class: nil
    assert_send_type "(String, object_class: Class, array_class: Class) -> untyped",
                     JSON, :parse, '{"a": [1]}', object_class: MyHash, array_class: MyArray
  end

  def test_parse!
    assert_send_type "(String) -> untyped",
                     JSON, :parse!, "[NaN]"
    assert_send_type "(String, symbolize_names: bool, object_class: Class) -> untyped",
                     JSON, :parse!, '{"a": 1}', symbolize_names: true, object_class: MyHash
  end

  def test_load_file
    with_json_file('{"a": [1, 2]}') do |path|
      assert_send_type "(String) -> untyped",
                       JSON, :load_file, path
      assert_send_type "(Pathname) -> untyped",
                       JSON, :load_file, Pathname(path)
      assert_send_type "(String, symbolize_names: bool, array_class: Class) -> untyped",
                       JSON, :load_file, path, symbolize_names: true, array_class: MyArray
    end
  end

  def test_load_file!
    with_json_file do |path|
      assert_send_type "(String) -> untyped",
                       JSON, :load_file!, path
      assert_send_type "(String, symbolize_names: bool) -> untyped",
                       JSON, :load_file!, path, symbolize_names: true
    end
  end

  def test_load
    assert_send_type "(String) -> untyped",
                     JSON, :load, "[1]"
    assert_send_type "(nil) -> untyped",
                     JSON, :load, nil
    assert_send_type "(StringIO) -> untyped",
                     JSON, :load, StringIO.new("[1]")
    assert_send_type "(JSON::_ReadableIO) -> untyped",
                     JSON, :load, ReadableIO.new(StringIO.new("[1]"))
    assert_send_type "(String, nil, symbolize_names: bool, allow_blank: bool) -> untyped",
                     JSON, :load, '{"a": 1}', nil, symbolize_names: true, allow_blank: false
    assert_send_type "(String, symbolize_names: bool) -> untyped",
                     JSON, :load, '{"a": 1}', symbolize_names: true
    assert_send_type "(String, ^(untyped) -> String) -> String",
                     JSON, :load, "[1]", ->(obj) { obj.to_s }
    assert_send_type "(String, ^(untyped) -> String, symbolize_names: bool) -> String",
                     JSON, :load, '{"a": 1}', ->(obj) { obj.to_s }, symbolize_names: true
    assert_send_type "(String, _ToProc) -> untyped",
                     JSON, :load, "[1]", Callable.new
  end

  def test_unsafe_load
    assert_send_type "(String) -> untyped",
                     JSON, :unsafe_load, "[1]"
    assert_send_type "(nil) -> untyped",
                     JSON, :unsafe_load, nil
    assert_send_type "(StringIO) -> untyped",
                     JSON, :unsafe_load, StringIO.new("[1]")
    assert_send_type "(String, symbolize_names: bool, allow_blank: bool) -> untyped",
                     JSON, :unsafe_load, '{"a": 1}', symbolize_names: true, allow_blank: false
    assert_send_type "(String, ^(untyped) -> String) -> String",
                     JSON, :unsafe_load, "[1]", ->(obj) { obj.to_s }
    assert_send_type "(String, _ToProc, symbolize_names: bool) -> untyped",
                     JSON, :unsafe_load, '{"a": 1}', Callable.new, symbolize_names: true
  end
end

class JSONKernelTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::Kernel"

  def test_JSON
    assert_send_type "(String) -> untyped",
                     self, :JSON, "[1]"
    assert_send_type "(String, Hash[Symbol, untyped]) -> untyped",
                     self, :JSON, '{"a": 1}', { symbolize_names: true }
    assert_send_type "(Array[Integer]) -> String",
                     self, :JSON, [1]
    assert_send_type "(Array[Integer], Hash[Symbol, untyped]) -> String",
                     self, :JSON, [1], { indent: "  " }
    assert_send_type "(Array[Integer], nil) -> String",
                     self, :JSON, [1], nil
  end
end

class JSONGeneratorMethodsTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::GeneratorMethods"

  def test_to_json
    [nil, true, false, 1, 1.5, "foo", :foo, [1], { "a" => 1 }, Object.new].each do |object|
      assert_send_type "() -> String",
                       object, :to_json
      assert_send_type "(nil) -> String",
                       object, :to_json, nil
      assert_send_type "(JSON::State) -> String",
                       object, :to_json, JSON::State.new
      assert_send_type "(Hash[Symbol, untyped]) -> String",
                       object, :to_json, { indent: "  " }
      assert_send_type "(JSON::State, Integer) -> String",
                       object, :to_json, JSON::State.new, 1
    end
  end
end

class JSONParserErrorTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::ParserError"

  def parser_error(source = '{"articles": [{"title": invalid}]}')
    JSON.parse(source)
  rescue JSON::ParserError => error
    error
  end

  def test_line
    assert_send_type "() -> Integer",
                     parser_error, :line
    assert_send_type "() -> nil",
                     JSON::ParserError.new("error"), :line
  end

  def test_column
    assert_send_type "() -> Integer",
                     parser_error, :column
    assert_send_type "() -> nil",
                     JSON::ParserError.new("error"), :column
  end

  def test_json_path
    assert_send_type "() -> String",
                     parser_error, :json_path
    assert_send_type "() -> nil",
                     JSON::ParserError.new("error"), :json_path
  end
end

class JSONGeneratorErrorTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::GeneratorError"

  def test_invalid_object
    assert_send_type "() -> untyped",
                     JSON::GeneratorError.new("error", Object.new), :invalid_object
    assert_send_type "() -> untyped",
                     JSON::GeneratorError.new("error"), :invalid_object
  end
end

class JSONFragmentSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "singleton(::JSON::Fragment)"

  def test_new
    assert_send_type "(String) -> JSON::Fragment",
                     JSON::Fragment, :new, "[1]"
    with_string("[1]") do |json|
      assert_send_type "(string) -> JSON::Fragment",
                       JSON::Fragment, :new, json
    end
  end

  def test_aref
    assert_send_type "(String) -> JSON::Fragment",
                     JSON::Fragment, :[], "[1]"
    with_string("[1]") do |json|
      assert_send_type "(string) -> JSON::Fragment",
                       JSON::Fragment, :[], json
    end
  end
end

class JSONFragmentTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::Fragment"

  def test_json
    assert_send_type "() -> String",
                     JSON::Fragment.new("[1]"), :json
  end

  def test_to_json
    assert_send_type "() -> String",
                     JSON::Fragment.new("[1]"), :to_json
    assert_send_type "(JSON::State) -> String",
                     JSON::Fragment.new("[1]"), :to_json, JSON::State.new
  end
end

class JSONCoderSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "singleton(::JSON::Coder)"

  def test_new
    assert_send_type "() -> JSON::Coder",
                     JSON::Coder, :new
    assert_send_type "(symbolize_names: bool, allow_trailing_comma: bool, script_safe: bool) -> JSON::Coder",
                     JSON::Coder, :new, symbolize_names: true, allow_trailing_comma: true, script_safe: true
    assert_send_type "(object_class: Class, array_class: Class, on_load: ^(untyped) -> untyped, strict: true) -> JSON::Coder",
                     JSON::Coder, :new, object_class: Hash, array_class: Array, on_load: ->(obj) { obj }, strict: true
    assert_send_type "(object_class: nil, array_class: nil, on_load: nil) -> JSON::Coder",
                     JSON::Coder, :new, object_class: nil, array_class: nil, on_load: nil
    assert_send_type "() { (untyped, bool) -> untyped } -> JSON::Coder",
                     JSON::Coder, :new do |object, is_key| object.to_s end
  end
end

class JSONCoderTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::Coder"

  def test_dump
    assert_send_type "(Array[Integer]) -> String",
                     JSON::Coder.new, :dump, [1]
    assert_send_type "(Array[Integer], nil) -> String",
                     JSON::Coder.new, :dump, [1], nil
    assert_send_type "(Array[Integer], StringIO) -> StringIO",
                     JSON::Coder.new, :dump, [1], StringIO.new
  end

  def test_generate
    assert_send_type "(Array[Integer]) -> String",
                     JSON::Coder.new, :generate, [1]
    assert_send_type "(Array[Integer], StringIO) -> StringIO",
                     JSON::Coder.new, :generate, [1], StringIO.new
  end

  def test_load
    assert_send_type "(String) -> untyped",
                     JSON::Coder.new, :load, "[1]"
    with_string("[1]") do |source|
      assert_send_type "(string) -> untyped",
                       JSON::Coder.new, :load, source
    end
  end

  def test_parse
    assert_send_type "(String) -> untyped",
                     JSON::Coder.new, :parse, "[1]"
  end

  def test_load_file
    Tempfile.create(["rbs-json", ".json"]) do |file|
      file.write("[1]")
      file.close

      with_path(file.path) do |path|
        assert_send_type "(path) -> untyped",
                         JSON::Coder.new, :load_file, path
      end
    end
  end
end

class JSONStateSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "singleton(::JSON::Ext::Generator::State)"

  def test_new
    assert_send_type "() -> JSON::Ext::Generator::State",
                     JSON::Ext::Generator::State, :new
    assert_send_type "(nil) -> JSON::Ext::Generator::State",
                     JSON::Ext::Generator::State, :new, nil
    assert_send_type "(Hash[Symbol, untyped]) -> JSON::Ext::Generator::State",
                     JSON::Ext::Generator::State, :new, { indent: "  ", sort_keys: true }
  end

  def test_from_state
    assert_send_type "(nil) -> JSON::Ext::Generator::State",
                     JSON::Ext::Generator::State, :from_state, nil
    assert_send_type "(Hash[Symbol, untyped]) -> JSON::Ext::Generator::State",
                     JSON::Ext::Generator::State, :from_state, { indent: "  " }
    assert_send_type "(JSON::Ext::Generator::State) -> JSON::Ext::Generator::State",
                     JSON::Ext::Generator::State, :from_state, JSON::State.new
  end
end

class JSONStateTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::Ext::Generator::State"

  class ToHash
    def to_hash
      { indent: "  " }
    end
  end

  class Callable
    def to_proc
      ->(object, is_key) { object.to_s }
    end
  end

  def test_string_options
    %i[indent space space_before object_nl array_nl].each do |name|
      assert_send_type "() -> String",
                       JSON::State.new, name
      assert_send_type "() -> String",
                       JSON::State.new({ name => " " }), name
      assert_send_type "(String) -> nil",
                       JSON::State.new, :"#{name}=", " "
      assert_send_type "(nil) -> nil",
                       JSON::State.new, :"#{name}=", nil
    end
  end

  def test_boolean_options
    %i[allow_nan? ascii_only? check_circular? rfc8785? script_safe script_safe? strict strict?].each do |name|
      assert_send_type "() -> bool",
                       JSON::State.new, name
    end

    %i[allow_nan= ascii_only= script_safe= strict=].each do |name|
      with_boolish do |boolish|
        assert_send_type "(boolish) -> nil",
                         JSON::State.new, name, boolish
      end
    end

    with_boolish do |boolish|
      assert_send_type "(boolish) -> bool",
                       JSON::State.new, :rfc8785=, boolish
    end
  end

  def test_as_json
    assert_send_type "() -> false",
                     JSON::State.new, :as_json
    assert_send_type "() -> Proc",
                     JSON::State.new(as_json: ->(object, is_key) { object.to_s }), :as_json
  end

  def test_as_json=
    assert_send_type "(Proc) -> nil",
                     JSON::State.new, :as_json=, ->(object, is_key) { object.to_s }
    assert_send_type "(_ToProc) -> nil",
                     JSON::State.new, :as_json=, Callable.new
  end

  def test_buffer_initial_length
    assert_send_type "() -> Integer",
                     JSON::State.new, :buffer_initial_length
    assert_send_type "(Integer) -> nil",
                     JSON::State.new, :buffer_initial_length=, 128
  end

  def test_depth
    assert_send_type "() -> Integer",
                     JSON::State.new, :depth
    with_int(1) do |depth|
      assert_send_type "(int) -> nil",
                       JSON::State.new, :depth=, depth
    end
    assert_send_type "(nil) -> nil",
                     JSON::State.new, :depth=, nil
  end

  def test_max_nesting
    assert_send_type "() -> Integer",
                     JSON::State.new, :max_nesting
    with_int(10) do |depth|
      assert_send_type "(int) -> nil",
                       JSON::State.new, :max_nesting=, depth
    end
    assert_send_type "(nil) -> nil",
                     JSON::State.new, :max_nesting=, nil
  end

  def test_sort_keys
    assert_send_type "() -> false",
                     JSON::State.new, :sort_keys
    assert_send_type "() -> Proc",
                     JSON::State.new(sort_keys: true), :sort_keys
  end

  def test_sort_keys=
    assert_send_type "(true) -> Proc",
                     JSON::State.new, :sort_keys=, true
    assert_send_type "(false) -> false",
                     JSON::State.new, :sort_keys=, false
    assert_send_type "(nil) -> false",
                     JSON::State.new, :sort_keys=, nil
    assert_send_type "(Proc) -> Proc",
                     JSON::State.new, :sort_keys=, ->(hash) { hash.sort.to_h }
  end

  def test_configure
    assert_send_type "(Hash[Symbol, untyped]) -> JSON::Ext::Generator::State",
                     JSON::State.new, :configure, { indent: "  " }
    assert_send_type "(_ToHash[Symbol, untyped]) -> JSON::Ext::Generator::State",
                     JSON::State.new, :configure, ToHash.new
  end

  def test_merge
    assert_send_type "(Hash[Symbol, untyped]) -> JSON::Ext::Generator::State",
                     JSON::State.new, :merge, { indent: "  " }
  end

  def test_generate
    assert_send_type "(Array[Integer]) -> String",
                     JSON::State.new, :generate, [1]
    assert_send_type "(Array[Integer], nil) -> String",
                     JSON::State.new, :generate, [1], nil
    assert_send_type "(Array[Integer], StringIO) -> StringIO",
                     JSON::State.new, :generate, [1], StringIO.new
  end

  def test_to_h
    assert_send_type "() -> Hash[Symbol, untyped]",
                     JSON::State.new, :to_h
    assert_send_type "() -> Hash[Symbol, untyped]",
                     JSON::State.new, :to_hash
  end
end

class JSONExtParserSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "singleton(::JSON::Ext::Parser)"

  def test_new
    assert_send_type "(String) -> JSON::Ext::Parser",
                     JSON::Ext::Parser, :new, "[1]"
    assert_send_type "(String, nil) -> JSON::Ext::Parser",
                     JSON::Ext::Parser, :new, "[1]", nil
    assert_send_type "(String, Hash[Symbol, untyped]) -> JSON::Ext::Parser",
                     JSON::Ext::Parser, :new, "[1]", { symbolize_names: true }
  end

  def test_parse
    assert_send_type "(String, nil) -> untyped",
                     JSON::Ext::Parser, :parse, "[1]", nil
    assert_send_type "(String, Hash[Symbol, untyped]) -> untyped",
                     JSON::Ext::Parser, :parse, '{"a": 1}', { symbolize_names: true }
  end
end

class JSONExtParserTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::Ext::Parser"

  def test_parse
    assert_send_type "() -> untyped",
                     JSON::Ext::Parser.new("[1]"), :parse
  end

  def test_source
    assert_send_type "() -> String",
                     JSON::Ext::Parser.new("[1]"), :source
  end
end

class JSONResumableParserSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "singleton(::JSON::ResumableParser)"

  def test_new
    assert_send_type "() -> JSON::ResumableParser",
                     JSON::ResumableParser, :new
    assert_send_type "(symbolize_names: bool, max_nesting: Integer) -> JSON::ResumableParser",
                     JSON::ResumableParser, :new, symbolize_names: true, max_nesting: 10
  end
end

class JSONResumableParserTest < Test::Unit::TestCase
  include TestHelper

  library "json"
  testing "::JSON::ResumableParser"

  def test_lshift
    assert_send_type "(String) -> JSON::ResumableParser",
                     JSON::ResumableParser.new, :<<, "[1, 2"
    with_string("[1, 2") do |string|
      assert_send_type "(string) -> JSON::ResumableParser",
                       JSON::ResumableParser.new, :<<, string
    end
  end

  def test_clear
    assert_send_type "() -> JSON::ResumableParser",
                     JSON::ResumableParser.new << "[1, 2", :clear
  end

  def test_parse
    assert_send_type "() -> false",
                     JSON::ResumableParser.new << "[1, 2", :parse
    assert_send_type "() -> true",
                     JSON::ResumableParser.new << "[1, 2]", :parse
  end

  def test_value
    parser = JSON::ResumableParser.new << "[1, 2]"
    parser.parse

    assert_send_type "() -> bool",
                     parser, :value?
    assert_send_type "() -> untyped",
                     parser, :value
    assert_send_type "() -> bool",
                     parser, :value?
  end

  def test_partial_value
    parser = JSON::ResumableParser.new << "[1, [2, 3,"
    parser.parse

    assert_send_type "() -> bool",
                     parser, :partial_value?
    assert_send_type "() -> untyped",
                     parser, :partial_value
    assert_send_type "() -> bool",
                     JSON::ResumableParser.new, :partial_value?
    assert_send_type "() -> untyped",
                     JSON::ResumableParser.new, :partial_value
  end

  def test_rest
    parser = JSON::ResumableParser.new << '{ "message": "unterminated'
    parser.parse

    assert_send_type "() -> String",
                     parser, :rest
    assert_send_type "() -> String",
                     JSON::ResumableParser.new, :rest
  end

  def test_eos?
    assert_send_type "() -> bool",
                     JSON::ResumableParser.new, :eos?
    assert_send_type "() -> bool",
                     JSON::ResumableParser.new << "[1", :eos?
  end

  def test_empty?
    assert_send_type "() -> bool",
                     JSON::ResumableParser.new, :empty?
    assert_send_type "() -> bool",
                     JSON::ResumableParser.new << "[1", :empty?
  end

  def test_parsed_bytes
    parser = JSON::ResumableParser.new << "[1, 2"
    parser.parse

    assert_send_type "() -> Integer",
                     parser, :parsed_bytes
  end
end
