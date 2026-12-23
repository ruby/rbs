require_relative "test_helper"
require "io/console"
require "io/console/size"

class IOConsoleSingletonTest < Test::Unit::TestCase
  include TestHelper

  library 'io-console'
  testing "singleton(::IO)"

  def test_io_console
    assert_send_type "() -> File?",
                     IO, :console
    assert_send_type "(:close) -> nil",
                     IO, :console, :close
  end

  def test_io_console_size
    assert_send_type "() -> [Integer, Integer]",
                     IO, :console_size
  end

  def test_io_default_console_size
    assert_send_type "() -> [Integer, Integer]",
                     IO, :default_console_size
  end
end

class IOConsoleTest < Test::Unit::TestCase
  include TestHelper

  library 'io-console'
  testing "::IO"

  private def helper
    require 'pty'
    m, s = PTY.open
  rescue RuntimeError, LoadError
    omit $!
  else
    yield m, s
  ensure
    m.close if m
    s.close if s
  end

  def test_io_console_mode
    helper { |m, s|
      assert_send_type "() -> IO::Console::Mode",
                       s, :console_mode
    }
  end

  def test_io_console_mode_set
    helper { |m, s|
      assert_send_type "(IO::Console::Mode mode) -> IO::Console::Mode",
                       s, :console_mode=, s.console_mode
    }
  end

  def test_io_cooked
    helper { |m, s|
      assert_send_type "() { (IO) -> void } -> void",
                       s, :cooked do end
    }
  end

  def test_io_echo_p
    helper { |m, s|
      assert_send_type "() -> bool",
                       s, :echo?
    }
  end

  def test_io_hide_cursor
    omit "IO#hide_cursor is not available" unless IO.method_defined?(:hide_cursor)

    helper { |m, s|
      assert_send_type "() -> IO",
                       s, :hide_cursor
    }
  end

  def test_io_input_pending?
    omit "IO#input_pending? is not available" unless IO.method_defined?(:input_pending?)

    helper { |m, s|
      assert_send_type "() -> bool",
                       s, :input_pending?
    }
  end

  def test_io_echo_set
    helper { |m, s|
      assert_send_type "(bool) -> IO",
                       s, :echo=, true
      assert_send_type "(nil) -> IO",
                       s, :echo=, nil
    }
  end

  def test_io_getch
    helper { |m, s|
      assert_send_type "(min: Integer, time: Float) -> nil",
                       s, :getch, min: 0, time: 0.1
      m.print "a"
      assert_send_type "(min: Integer, time: Rational, intr: bool) -> String",
                       s, :getch, min: 1, time: 1r, intr: true
      m.print "a"
      assert_send_type "(min: nil, time: nil, intr: nil) -> String",
                       s, :getch, min: nil, time: nil, intr: nil
    }
  end

  def test_io_getpass
    helper { |m, s|
      m.print "secret\n"
      assert_send_type "() -> String",
                       s, :getpass
      m.print "secret\n"
      assert_send_type "(String) -> String",
                       s, :getpass, "Password: "
    }

    helper { |m, s|
      m.print "\x04" # EOF
      assert_send_type "() -> nil",
                       s, :getpass
    }
  end

  def test_io_winsize_set
    helper { |m, s|
      assert_send_type "([Integer, Integer]) -> IO",
                       s, :winsize=, [24, 80]
      assert_send_type "([Integer, Integer, Integer, Integer]) -> IO",
                       s, :winsize=, [24, 80, 0, 0]
      assert_send_type "([Integer, Integer, nil, nil]) -> IO",
                       s, :winsize=, [24, 80, nil, nil]
    }
  end

  def test_io_cursor_set
    helper { |m, s|
      assert_send_type "([Integer, Integer]) -> IO",
                       s, :cursor=, [1, 2]
    }
  end

  def test_io_raw_bang
    helper { |m, s|
      assert_send_type "(min: Integer, time: Float, intr: bool) -> IO",
                       s, :raw!, min: 0, time: 0.5, intr: false
    }
  end

  def test_io_noecho
    helper { |m, s|
      assert_send_type "() { (IO) -> void } -> void",
                       s, :noecho do end
    }
  end

  def test_io_raw
    helper { |m, s|
      assert_send_type "() { (IO) -> void } -> void",
                       s, :raw do end
    }
  end

  def test_io_winsize
    helper { |m, s|
      assert_send_type "() -> [Integer, Integer]",
                       s, :winsize
    }
  end

  def test_io_show_cursor
    omit "IO#show_cursor is not available" unless IO.method_defined?(:show_cursor)

    helper { |m, s|
      assert_send_type "() -> IO",
                       s, :show_cursor
    }
  end

  def test_io_ttyname
    helper { |m, s|
      assert_send_type "() -> String",
                       s, :ttyname
    }

    IO.pipe do |r, w|
      assert_send_type "() -> nil",
                       r, :ttyname
    end
  end
end

class IOConsoleModeTest < Test::Unit::TestCase
  include TestHelper

  library 'io-console'
  testing "::IO::Console::Mode"

  private def mode
    require 'pty'
    m, s = PTY.open
  rescue RuntimeError, LoadError
    omit $!
  else
    yield s.console_mode
  ensure
    m.close if m
    s.close if s
  end

  def test_echo
    omit "IO::Console::Mode#echo is not available" unless defined?(IO::Console::Mode) && IO::Console::Mode.method_defined?(:echo)

    mode { |mode|
      assert_send_type "() -> bool",
                       mode, :echo
    }
  end

  def test_echo?
    omit "IO::Console::Mode#echo? is not available" unless defined?(IO::Console::Mode) && IO::Console::Mode.method_defined?(:echo?)

    mode { |mode|
      assert_send_type "() -> bool",
                       mode, :echo?
    }
  end

  def test_echo=
    omit "IO::Console::Mode#echo= is not available" unless defined?(IO::Console::Mode) && IO::Console::Mode.method_defined?(:echo=)

    mode { |mode|
      assert_send_type "(bool) -> IO::Console::Mode",
                       mode, :echo=, false
    }
  end

  def test_min
    omit "IO::Console::Mode#min is not available" unless defined?(IO::Console::Mode) && IO::Console::Mode.method_defined?(:min)

    mode { |mode|
      assert_send_type "() -> Integer",
                       mode, :min
    }
  end

  def test_min=
    omit "IO::Console::Mode#min= is not available" unless defined?(IO::Console::Mode) && IO::Console::Mode.method_defined?(:min=)

    mode { |mode|
      assert_send_type "(Integer) -> Integer",
                       mode, :min=, 1
      assert_send_type "(nil) -> nil",
                       mode, :min=, nil
    }
  end

  def test_time
    omit "IO::Console::Mode#time is not available" unless defined?(IO::Console::Mode) && IO::Console::Mode.method_defined?(:time)

    mode { |mode|
      assert_send_type "() -> Rational",
                       mode, :time
    }
  end

  def test_time=
    omit "IO::Console::Mode#time= is not available" unless defined?(IO::Console::Mode) && IO::Console::Mode.method_defined?(:time=)

    mode { |mode|
      assert_send_type "(Float) -> Float",
                       mode, :time=, 0.5
      assert_send_type "(nil) -> nil",
                       mode, :time=, nil
    }
  end
end
