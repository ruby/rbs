require_relative "test_helper"

class Open3SingletonTest < Test::Unit::TestCase
  include TestHelper

  library "open3"
  testing "singleton(::Open3)"

  def test_VERSION
    assert_const_type "String", "Open3::VERSION"
  end

  def test_capture2
    assert_send_type "(*::String) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2, 'echo "Foo"'
    assert_send_type "(*::String, binmode: boolish) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2, 'echo "Foo"', binmode: true
    assert_send_type "(*::String, stdin_data: ::String) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2, "#{RUBY_EXECUTABLE} -e 'puts STDIN.read'", stdin_data: 'Foo'
    assert_send_type "(::Hash[::String, ::String], *::String) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2, { 'FOO' => 'BAR' }, "echo $FOO"
  end

  def test_capture2e
    assert_send_type "(*::String) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2e, 'echo "Foo"'
    assert_send_type "(*::String, binmode: boolish) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2e, 'echo "Foo"', binmode: true
    assert_send_type "(*::String, stdin_data: ::String) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2e, "#{RUBY_EXECUTABLE} -e 'puts STDIN.read'", stdin_data: 'Foo'
    assert_send_type "(::Hash[::String, ::String], *::String) -> [ ::String, ::Process::Status ]",
                     Open3, :capture2e, { 'FOO' => 'BAR' }, "echo $FOO"
  end

  def test_capture3
    assert_send_type "(*::String) -> [ ::String, ::String, ::Process::Status ]",
                     Open3, :capture3, 'echo "Foo"'
    assert_send_type "(*::String, binmode: boolish) -> [ ::String, ::String, ::Process::Status ]",
                     Open3, :capture3, 'echo "Foo"', binmode: true
    assert_send_type "(*::String, stdin_data: ::String) -> [ ::String, ::String, ::Process::Status ]",
                     Open3, :capture3, "#{RUBY_EXECUTABLE} -e 'puts STDIN.read'", stdin_data: 'Foo'
    assert_send_type "(::Hash[::String, ::String], *::String) -> [ ::String, ::String, ::Process::Status ]",
                     Open3, :capture3, { 'FOO' => 'BAR' }, "echo $FOO"
  end

  def test_popen2
    assert_send_type "(*::String) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2, 'echo "Foo"'
    assert_send_type "(*::String, unsetenv_others: bool) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2, 'echo "Foo"', unsetenv_others: false
    assert_send_type "(*::String, close_others: bool) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2, 'echo "Foo"', close_others: true
    assert_send_type "(*::String, chdir: ::String) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2, 'echo "Foo"', chdir: '.'
    assert_send_type "(::Hash[::String, ::String], ::String) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2, { 'FOO' => 'BAR' }, "echo $FOO"

    assert_send_type "(::String) { (::IO, ::IO, ::Process::Waiter) -> [::IO, ::IO, ::Process::Waiter] } -> [::IO, ::IO, ::Process::Waiter]",
                     Open3, :popen2, 'echo "Foo"' do |*args| args end
    assert_send_type "(::Hash[::String, ::String], ::String) { (::IO, ::IO, ::Process::Waiter) -> [::IO, ::IO, ::Process::Waiter] } -> [::IO, ::IO, ::Process::Waiter]",
                     Open3, :popen2, { 'FOO' => 'BAR' }, 'echo $FOO' do |*args| args end
  end

  def test_popen3
    assert_send_type "(::String) -> [ ::IO, ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen3, 'echo "Foo"'
    assert_send_type "(::String, unsetenv_others: bool) -> [ ::IO, ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen3, 'echo "Foo"', unsetenv_others: false
    assert_send_type "(::String, close_others: bool) -> [ ::IO, ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen3, 'echo "Foo"', close_others: true
    assert_send_type "(::String, chdir: ::String) -> [ ::IO, ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen3, 'echo "Foo"', chdir: '.'
    assert_send_type "(::Hash[::String, ::String], ::String) -> [ ::IO, ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen3, { 'FOO' => 'BAR' }, "echo $FOO"

    assert_send_type "(::String) { (::IO, ::IO, ::IO, ::Process::Waiter) -> [::IO, ::IO, ::IO, ::Process::Waiter] } -> [::IO, ::IO, ::IO, ::Process::Waiter]",
                     Open3, :popen3, 'echo "Foo"' do |*args| args end
    assert_send_type "(::Hash[::String, ::String], ::String) { (::IO, ::IO, ::IO, ::Process::Waiter) -> [::IO, ::IO, ::IO, ::Process::Waiter] } -> [::IO, ::IO, ::IO, ::Process::Waiter]",
                     Open3, :popen3, { 'FOO' => 'BAR' }, 'echo $FOO' do |*args| args end
  end
  def test_popen2e
    assert_send_type "(*::String) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2e, 'echo "Foo"'
    assert_send_type "(*::String, chdir: ::String) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2e, 'echo "Foo"', chdir: '.'
    assert_send_type "(::Hash[::String, ::String], ::String) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     Open3, :popen2e, { 'FOO' => 'BAR' }, "echo $FOO"
    assert_send_type "(::String) { (::IO, ::IO, ::Process::Waiter) -> ::String? } -> ::String?",
                     Open3, :popen2e, 'echo "Foo"' do |_i, oe, _t| oe.gets end
  end

  def test_pipeline
    assert_send_type "(*::String) -> ::Array[::Process::Status]",
                     Open3, :pipeline, 'true', 'cat'
    assert_send_type "(*::Array[::String]) -> ::Array[::Process::Status]",
                     Open3, :pipeline, ['true'], ['cat']
    assert_send_type "(*::String, out: ::String) -> ::Array[::Process::Status]",
                     Open3, :pipeline, 'echo "Foo"', 'cat', out: File::NULL
  end

  def test_pipeline_r
    assert_send_type "(*::String) -> [ ::IO, ::Array[::Process::Waiter] ]",
                     Open3, :pipeline_r, 'echo "Foo"', 'cat'
    assert_send_type "(*::String) { (::IO, ::Array[::Process::Waiter]) -> ::String } -> ::String",
                     Open3, :pipeline_r, 'echo "Foo"', 'cat' do |o, _ts| o.read end
  end

  def test_pipeline_rw
    assert_send_type "(*::String) -> [ ::IO, ::IO, ::Array[::Process::Waiter] ]",
                     Open3, :pipeline_rw, 'cat', 'cat'
    assert_send_type "(*::String) { (::IO, ::IO, ::Array[::Process::Waiter]) -> ::String } -> ::String",
                     Open3, :pipeline_rw, 'cat', 'cat' do |i, o, _ts| i.puts "Foo"; i.close; o.read end
  end

  def test_pipeline_start
    assert_send_type "(*::String, out: ::String) -> ::Array[::Process::Waiter]",
                     Open3, :pipeline_start, 'echo "Foo"', 'cat', out: File::NULL
    assert_send_type "(*::String, out: ::String) { (::Array[::Process::Waiter]) -> ::Integer } -> ::Integer",
                     Open3, :pipeline_start, 'echo "Foo"', 'cat', out: File::NULL do |ts| ts.size end
  end

  def test_pipeline_w
    assert_send_type "(*::String, out: ::String) -> [ ::IO, ::Array[::Process::Waiter] ]",
                     Open3, :pipeline_w, 'cat', 'cat', out: File::NULL
    assert_send_type "(*::String, out: ::String) { (::IO, ::Array[::Process::Waiter]) -> nil } -> nil",
                     Open3, :pipeline_w, 'cat', 'cat', out: File::NULL do |i, _ts| i.puts "Foo"; nil end
  end
end

class Open3InstanceTest < Test::Unit::TestCase
  include TestHelper

  library "open3"
  testing "::Open3"

  class CustomOpen3
    include Open3
  end

  def test_capture2
    assert_send_type "(*::String) -> [ ::String, ::Process::Status ]",
                     CustomOpen3.new, :capture2, 'echo "Foo"'
  end

  def test_capture2e
    assert_send_type "(*::String) -> [ ::String, ::Process::Status ]",
                     CustomOpen3.new, :capture2e, 'echo "Foo"'
  end

  def test_popen2
    assert_send_type "(::String) -> [ ::IO, ::IO, ::Process::Waiter ]",
                     CustomOpen3.new, :popen2, 'echo "Foo"'
  end

  def test_popen3
    assert_send_type "(::String) -> [ ::IO, ::IO, ::IO, ::Process::Waiter ]",
                     CustomOpen3.new, :popen3, 'echo "Foo"'
  end
end
