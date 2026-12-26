require_relative "test_helper"

require "erb"

class ERBTest < StdlibTest
  target ERB
  library "erb"

  def test_version
    ERB.version
  end

  def test_initialize
    ERB.new(template)
    ERB.new(template, eoutvar: '_erb')
    ERB.new(template, trim_mode: nil)
    ERB.new(template, trim_mode: 1)
    ERB.new(template, trim_mode: '%')
    ERB.new(template, trim_mode: '%', eoutvar: '_erb')
  end

  def test_src
    ERB.new(template).src
  end

  def test_encoding
    ERB.new(template).encoding
  end

  def test_filename
    erb = ERB.new(template)
    erb.filename
    erb.filename = nil
    erb.filename
    erb.filename = '(eval)'
    erb.filename
  end

  def test_lineno
    erb = ERB.new(template)
    erb.lineno
    erb.lineno = 100
    erb.lineno
  end

  def test_location
    erb = ERB.new(template)
    erb.location = ['(eval)', 100]
  end

  def test_run
    erb = ERB.new('')
    erb.run
    erb.run(binding)
  end

  def test_result
    erb = ERB.new(template)
    erb.result
    erb.result(binding)
  end

  def test_result_with_hash
    erb = ERB.new(template)
    erb.result_with_hash({})
    erb.result_with_hash({ 'foo' => 'bar' })
  end

  def test_def_method
    erb = ERB.new(template)
    erb.def_method(Module.new, 'erb')
    erb.def_method(Module.new, 'erb', 'ERB')
  end

  def test_def_module
    erb = ERB.new(template)
    erb.def_module
    erb.def_module('erb')
  end

  def test_def_class
    erb = ERB.new(template)
    erb.def_class
    erb.def_class(Object)
    erb.def_class(Object, 'erb')
  end

  private

  def template
    '<%= ERB.version %>'
  end
end

class ERBUtilSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "erb"
  testing "singleton(::ERB::Util)"

  def test_VERSION
    assert_const_type "String", "ERB::VERSION"
  end

  def test_html_escape
    assert_send_type "(String str) -> String",
                     ERB::Util, :html_escape, "abc"
    assert_send_type "(Integer s) -> String",
                     ERB::Util, :html_escape, 123
    assert_send_type "(nil s) -> String",
                     ERB::Util, :html_escape, nil
    assert_send_type "(String str) -> String",
                     ERB::Util, :h, "abc"
    assert_send_type "(Integer s) -> String",
                     ERB::Util, :h, 123
    assert_send_type "(nil s) -> String",
                     ERB::Util, :h, nil
  end

  def test_url_encode
    assert_send_type "(String str) -> String",
                     ERB::Util, :url_encode, "abc"
    assert_send_type "(Integer s) -> String",
                     ERB::Util, :url_encode, 123
    assert_send_type "(nil s) -> String",
                     ERB::Util, :url_encode, nil
    assert_send_type "(String str) -> String",
                     ERB::Util, :u, "abc"
    assert_send_type "(Integer s) -> String",
                     ERB::Util, :u, 123
    assert_send_type "(nil s) -> String",
                     ERB::Util, :u, nil
  end
end

class ERBUtilTest < Test::Unit::TestCase
  include TestHelper
  class Mock
    include ERB::Util
  end

  library "erb"
  testing "::ERB::Util"

  def test_html_escape
    assert_send_type "(String str) -> String",
                     Mock.new, :html_escape, "abc"
    assert_send_type "(Integer s) -> String",
                     Mock.new, :html_escape, 123
    assert_send_type "(nil s) -> String",
                     Mock.new, :html_escape, nil
    assert_send_type "(String str) -> String",
                     Mock.new, :h, "abc"
    assert_send_type "(Integer s) -> String",
                     Mock.new, :h, 123
    assert_send_type "(nil s) -> String",
                     Mock.new, :h, nil
  end

  def test_url_encode
    assert_send_type "(String str) -> String",
                     Mock.new, :url_encode, "abc"
    assert_send_type "(Integer s) -> String",
                     Mock.new, :url_encode, 123
    assert_send_type "(nil s) -> String",
                     Mock.new, :url_encode, nil
    assert_send_type "(String str) -> String",
                     Mock.new, :u, "abc"
    assert_send_type "(Integer s) -> String",
                     Mock.new, :u, 123
    assert_send_type "(nil s) -> String",
                     Mock.new, :u, nil
  end
end

class ERBEscapeSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "erb"
  testing "singleton(::ERB::Escape)"

  def test_html_escape
    assert_send_type "(String s) -> String",
                     ERB::Escape, :html_escape, "<abc>"
    assert_send_type "(Integer s) -> String",
                     ERB::Escape, :html_escape, 123
    assert_send_type "(nil s) -> String",
                     ERB::Escape, :html_escape, nil
  end
end

class ERBDefMethodSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "erb"
  testing "singleton(::ERB::DefMethod)"

  def test_def_erb_method
    assert_send_type "(String, String) -> untyped",
                     ERB::DefMethod, :def_erb_method, "render()", File.expand_path(__FILE__)
  end
end

class ERBInstanceTest < Test::Unit::TestCase
  include TestHelper

  library "erb"
  testing "::ERB"

  def test_make_compiler
    assert_send_type "(nil) -> ERB::Compiler",
                     ERB.new(""), :make_compiler, nil
    assert_send_type "(String) -> ERB::Compiler",
                     ERB.new(""), :make_compiler, "%<>"
    assert_send_type "(Integer) -> ERB::Compiler",
                     ERB.new(""), :make_compiler, 1
  end

  def test_set_eoutvar
    erb = ERB.new("")
    assert_send_type "(ERB::Compiler) -> void",
                     erb, :set_eoutvar, erb.make_compiler(nil)
    assert_send_type "(ERB::Compiler, String) -> void",
                     erb, :set_eoutvar, erb.make_compiler(nil), "_foo"
  end
end

class ERBCompilerSingletonTest < Test::Unit::TestCase
  include TestHelper

  library "erb"
  testing "singleton(::ERB::Compiler)"

  def test_new
    assert_send_type "(nil) -> ERB::Compiler",
                     ERB::Compiler, :new, nil
    assert_send_type "(String) -> ERB::Compiler",
                     ERB::Compiler, :new, "-"
    assert_send_type "(Integer) -> ERB::Compiler",
                     ERB::Compiler, :new, 2
  end
end

class ERBCompilerTest < Test::Unit::TestCase
  include TestHelper

  library "erb"
  testing "::ERB::Compiler"

  def test_compile
    assert_send_type "(String) -> [String, Encoding, nil]",
                     ERB::Compiler.new(nil), :compile, "Hello <%= 1 %>"
    assert_send_type "(String) -> [String, Encoding, String]",
                     ERB::Compiler.new(nil), :compile, "<%# frozen_string_literal: true %>Hello"
  end

  def test_percent
    assert_send_type "() -> bool", ERB::Compiler.new(nil), :percent
    assert_send_type "() -> bool", ERB::Compiler.new("%"), :percent
  end

  def test_trim_mode
    assert_send_type "() -> nil", ERB::Compiler.new(nil), :trim_mode
    assert_send_type "() -> String", ERB::Compiler.new("%<>"), :trim_mode
    assert_send_type "() -> String", ERB::Compiler.new(1), :trim_mode
  end

  def test_commands
    compiler = ERB::Compiler.new(nil)
    assert_send_type "() -> String", compiler, :put_cmd
    assert_send_type "(String) -> String", compiler, :put_cmd=, "_erbout.<<"
    assert_send_type "() -> String", compiler, :insert_cmd
    assert_send_type "(String) -> String", compiler, :insert_cmd=, "_erbout.<<"
    assert_send_type "() -> Array[String]", compiler, :pre_cmd
    assert_send_type "(Array[String]) -> Array[String]", compiler, :pre_cmd=, ["_erbout = +''"]
    assert_send_type "() -> Array[String]", compiler, :post_cmd
    assert_send_type "(Array[String]) -> Array[String]", compiler, :post_cmd=, ["_erbout"]
  end
end
