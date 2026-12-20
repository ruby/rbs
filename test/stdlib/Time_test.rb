require_relative "test_helper"

class TimeTest < StdlibTest
  target Time

  def test_class_method_at
    Time.at(100)
    Time.at(946684800, 123456.789)
  end

  def test_class_method_gm
    Time.gm(2000, "jan", 1, 20, 15, 1)
  end

  def test_class_method_local
    Time.local(1991, 2, 22)
  end

  def test_class_method_now
    Time.now
  end

  def test_class_method_utc
    Time.utc(2000, "jan", 1, 20, 15, 1)
  end

  def test_class_method_mktime
    Time.mktime(2000, "jan", 1, 20, 15, 1)
  end

  def test_spaceship
    Time.local(1991, 2, 22) <=> Time.local(2000, 2, 22)
  end

  def test_eql?
    Time.local(1991, 2, 22).eql?(Time.local(2000, 2, 22))
    Time.local(1991, 2, 22).eql?(Time.local(1991, 2, 22))
  end

  def test_hash
    Time.local(1991, 2, 22).hash
  end

  def test_inspect
    Time.local(1991, 2, 22).inspect
  end

  def test_to_s
    Time.local(1991, 2, 22).to_s
  end

  def test_less_than
    Time.local(1991, 2, 22) < Time.local(2000, 2, 22)
  end

  def test_less_than_equal_to
    Time.local(1991, 2, 22) <= Time.local(2000, 2, 22)
  end

  def test_greater_than
    Time.local(1991, 2, 22) > Time.local(2000, 2, 22)
  end

  def test_greater_than_equal_to
    Time.local(1991, 2, 22) >= Time.local(2000, 2, 22)
  end

  def test_plus
    Time.now + 3
  end

  def test_minus
    Time.now - 3
    Time.now - Time.local(2000, 1, 1)
  end

  def test_asctime
    Time.new.asctime
  end

  def test_ctime
    Time.new.ctime
  end

  def test_day
    Time.new.day
  end

  def test_dst?
    Time.new.dst?
  end

  def test_friday?
    Time.local(1991, 2, 22).friday?
  end

  def test_getgm
    Time.new.getgm
  end

  def test_getlocal
    Time.new.getlocal
  end

  def test_getutc
    Time.new.getutc
  end

  def test_gmt?
    Time.new.gmt?
  end

  def test_gmt_offset
    Time.new.gmt_offset
  end

  def test_gmtime
    Time.new.gmtime
  end

  def test_hour
    Time.new.hour
  end

  def test_isdst
    Time.local(2000, 1, 1).isdst
  end

  def test_localtime
    t = Time.utc(2000, "jan", 1, 20, 15, 1)
    t.localtime
  end

  def test_mday
    Time.new.mday
  end

  def test_min
    Time.new.min
  end

  def test_mon
    Time.new.mon
  end

  def test_monday?
    Time.local(2003, 8, 4).monday?
  end

  def test_nsec
    Time.new.nsec
  end

  def test_round
    Time.new(2010, 3, 30, 5, 43, 25).round
    Time.new(1999,12,31, 23,59,59).round(4)
  end

  def test_saturday?
    Time.local(1991, 2, 23).saturday?
  end

  def test_sec
    Time.new.sec
  end

  def test_strftime
    t = Time.new(2007, 11, 19, 8, 37, 48, "-06:00")
    t.strftime("%m/%d/%Y")
  end

  def test_subsec
    Time.new.subsec
  end

  def test_sunday?
    Time.local(1991, 2, 24).sunday?
  end

  def test_thursday?
    Time.local(1991, 2, 21).thursday?
  end

  def test_to_a
    Time.new.to_a
  end

  def test_to_f
    Time.new.to_f
  end

  def test_to_i
    Time.new.to_i
  end

  def test_to_r
    Time.new.to_r
  end

  def test_tuesday?
    Time.local(1991, 2, 19).tuesday?
  end

  def test_tv_nsec
    Time.new.tv_nsec
  end

  def test_tv_sec
    Time.new.tv_sec
  end

  def test_tv_usec
    Time.new.tv_usec
  end

  def test_usec
    Time.new.usec
  end

  def test_utc
    Time.new.utc
  end

  def test_utc?
    t = Time.utc(2000, "jan", 1, 20, 15, 1)
    t.utc?
  end

  def test_utc_offset
    Time.new.utc_offset
  end

  def test_wday
    Time.new.wday
  end

  def test_wednesday?
    Time.local(1991, 2, 20).wednesday?
  end

  def test_yday
    Time.new.yday
  end

  def test_year
    Time.new.year
  end

  def test_zone
    Time.new.zone
  end

  def test_gmtoff
    Time.new.gmtoff
  end

  def test_month
    Time.new.month
  end

  def test_floor
    Time.new.floor
    Time.new.floor(1)
  end

  def test_ceil
    Time.new.ceil
    Time.new.ceil(1)
  end
end

class TimeSingletonTest < Test::Unit::TestCase
  include TestHelper
  testing "singleton(::Time)"

  class Timezone
    def local_to_utc(time) = time - 3600
    def utc_to_local(time) = time + 3600
  end

  class UtcToLocalOnly
    def utc_to_local(time) = time + 3600
  end

  def test_now
    assert_send_type(
      "() -> Time",
      Time, :now
    )
    assert_send_type(
      "(in: Integer) -> Time",
      Time, :now, in: 9*3600
    )
    assert_send_type(
      "(in: String) -> Time",
      Time, :now, in: "+09:00"
    )
    assert_send_type(
      "(in: nil) -> Time",
      Time, :now, in: nil
    )
    assert_send_type(
      "(in: Rational) -> Time",
      Time, :now, in: 7201/2r
    )
    assert_send_type(
      "(in: Float) -> Time",
      Time, :now, in: 3600.5
    )
    assert_send_type(
      "(in: Time::_Timezone) -> Time",
      Time, :now, in: Timezone.new
    )
    assert_send_type(
      "(in: Time::_UtcToLocal) -> Time",
      Time, :now, in: UtcToLocalOnly.new
    )
  end

  def test_at
    assert_send_type(
      "(Time) -> Time",
      Time, :at, Time.now
    )
    assert_send_type(
      "(Time, in: String) -> Time",
      Time, :at, Time.now, in: "+09:00"
    )
    assert_send_type(
      "(Integer) -> Time",
      Time, :at, Time.now.to_i
    )
    assert_send_type(
      "(Integer, in: String) -> Time",
      Time, :at, Time.now.to_i, in: "+04:00"
    )
    assert_send_type(
      "(Integer, Integer, :millisecond, in: String) -> Time",
      Time, :at, Time.now.to_i, 100, :millisecond, in: "+04:00"
    )
    assert_send_type(
      "(Integer, Integer) -> Time",
      Time, :at, 0, 500
    )
    assert_send_type(
      "(Integer, Float, in: String) -> Time",
      Time, :at, 0, 1.5, in: "+04:00"
    )
    assert_send_type(
      "(Rational, Rational) -> Time",
      Time, :at, 0r, 500r
    )
    assert_send_type(
      "(Integer, in: Rational) -> Time",
      Time, :at, 0, in: 7201/2r
    )
    assert_send_type(
      "(Integer, in: Time::_Timezone) -> Time",
      Time, :at, 0, in: Timezone.new
    )
    assert_send_type(
      "(Time, in: Time::_UtcToLocal) -> Time",
      Time, :at, Time.now, in: UtcToLocalOnly.new
    )
    assert_send_type(
      "(Integer, in: Time::_UtcToLocal) -> Time",
      Time, :at, 0, in: UtcToLocalOnly.new
    )
    assert_send_type(
      "(Integer, Integer, in: Time::_UtcToLocal) -> Time",
      Time, :at, 0, 1, in: UtcToLocalOnly.new
    )
    assert_send_type(
      "(Integer, Integer, :millisecond, in: Time::_UtcToLocal) -> Time",
      Time, :at, 0, 1, :millisecond, in: UtcToLocalOnly.new
    )
    assert_send_type(
      "(ToInt) -> Time",
      Time, :at, ToInt.new(0)
    )
    assert_send_type(
      "(ToInt, ToInt) -> Time",
      Time, :at, ToInt.new(0), ToInt.new(1)
    )
    assert_send_type(
      "(ToInt, ToInt, :nsec) -> Time",
      Time, :at, ToInt.new(0), ToInt.new(1), :nsec
    )
    assert_send_type(
      "(Float, Integer, :nanosecond) -> Time",
      Time, :at, 1.5, 1, :nanosecond
    )
    %i[millisecond usec microsecond nsec nanosecond].each do |unit|
      assert_send_type(
        "(Integer, Integer, Time::subsec_unit) -> Time",
        Time, :at, 0, 1, unit
      )
    end
  end

  def test_new
    assert_send_type(
      "() -> Time",
      Time, :new
    )
    assert_send_type(
      "(in: String) -> Time",
      Time, :new, in: "+08:00"
    )
    assert_send_type(
      "(Integer, Integer, Integer, Integer, Integer, Float, String) -> Time",
      Time, :new, 2022, 1, 3, 13, 22, 30.4, "Z"
    )
    assert_send_type(
      "(Integer, Integer, Integer, in: String) -> Time",
      Time, :new, 2022, 1, 3, in: "Z"
    )
    assert_send_type(
      "(String) -> Time",
      Time, :new, "2000-12-31 23:59:59.5"
    )
    assert_send_type(
      "(String, in: ToStr, precision: ToInt) -> Time",
      Time, :new, "2000-12-31 23:59:59.5", in: ToStr.new("+0900"), precision: ToInt.new(2)
    )
    assert_send_type(
      "(Integer, Integer, Integer, Integer, Integer, Integer, Rational) -> Time",
      Time, :new, 2022, 1, 3, 13, 22, 30, 7201/2r
    )
    assert_send_type(
      "(Integer, Integer, Integer, Integer, Integer, Integer, Time::_Timezone) -> Time",
      Time, :new, 2022, 1, 3, 13, 22, 30, Timezone.new
    )
    assert_send_type(
      "(Integer, Integer, Integer, in: Float) -> Time",
      Time, :new, 2022, 1, 3, in: 3600.5
    )
    assert_send_type(
      "(String, in: Time::_Timezone) -> Time",
      Time, :new, "2000-12-31 23:59:59.5", in: Timezone.new
    )
    assert_send_type(
      "(Integer, String, Integer, Integer, Integer, Integer) -> Time",
      Time, :new, 2000, "jan", 1, 20, 15, 1
    )
    assert_send_type(
      "(Integer, String) -> Time",
      Time, :new, 2000, "12"
    )
    assert_send_type(
      "(Integer, ToStr) -> Time",
      Time, :new, 2000, ToStr.new("dec")
    )
    assert_send_type(
      "(String, String, String, String, String, String) -> Time",
      Time, :new, "2000", "12", "15", "20", "15", "1"
    )
    assert_send_type(
      "(ToInt, ToInt, ToInt, ToInt, ToInt, ToInt) -> Time",
      Time, :new, ToInt.new(2000), ToInt.new(12), ToInt.new(15), ToInt.new(20), ToInt.new(15), ToInt.new(1)
    )
  end

  def test_local
    %i[local mktime].each do |method|
      assert_send_type(
        "(Integer, String, Integer, Integer, Integer, Integer, Integer) -> Time",
        Time, method, 2000, "jan", 1, 20, 15, 1, 0
      )
      assert_send_type(
        "(Integer, nil, nil, nil, nil, nil, nil) -> Time",
        Time, method, 2000, nil, nil, nil, nil, nil, nil
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, Integer, Integer, nil, nil, bool, nil) -> Time",
        Time, method, 1, 15, 20, 1, 1, 2000, nil, nil, false, nil
      )
      assert_send_type(
        "(nil, nil, nil, nil, String, Integer, Integer, Integer, bool, String) -> Time",
        Time, method, nil, nil, nil, nil, "jan", 2000, 6, 1, false, "JST"
      )
      assert_send_type(
        "(String) -> Time",
        Time, method, "2000"
      )
      assert_send_type(
        "(Integer, Integer, String) -> Time",
        Time, method, 2000, 12, "15"
      )
      assert_send_type(
        "(Integer, Integer, Integer, String) -> Time",
        Time, method, 2000, 12, 1, "5"
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, String) -> Time",
        Time, method, 2000, 12, 1, 1, "8"
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, Integer, String) -> Time",
        Time, method, 2000, 12, 1, 1, 1, "8"
      )
      assert_send_type(
        "(String, String, String, String, String, String, String) -> Time",
        Time, method, "2000", "08", "08", "08", "08", "08", "500"
      )
      assert_send_type(
        "(ToInt, ToStr, ToInt, ToInt, ToInt, ToInt, ToInt) -> Time",
        Time, method, ToInt.new(2000), ToStr.new("aug"), ToInt.new(8), ToInt.new(8), ToInt.new(8), ToInt.new(8), ToInt.new(500)
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, Integer, ToInt) -> Time",
        Time, method, 2000, 8, 8, 8, 8, ToInt.new(8)
      )
      assert_send_type(
        "(ToInt, nil, nil, nil, Integer, Integer, nil, nil, bool, nil) -> Time",
        Time, method, ToInt.new(8), nil, nil, nil, 1, 2000, nil, nil, false, nil
      )
      assert_send_type(
        "(String, String, String, String, String, String, Symbol, Symbol, Symbol, Symbol) -> Time",
        Time, method, "1", "15", "20", "1", "1", "2000", :ignored, :ignored, :ignored, :ignored
      )
    end
  end

  def test_utc
    %i[utc gm].each do |method|
      assert_send_type(
        "(Integer, String, Integer, Integer, Integer, Integer, Integer) -> Time",
        Time, method, 2000, "jan", 1, 20, 15, 1, 0
      )
      assert_send_type(
        "(Integer, nil, nil, nil, nil, nil, nil) -> Time",
        Time, method, 2000, nil, nil, nil, nil, nil, nil
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, Integer, Integer, nil, nil, bool, nil) -> Time",
        Time, method, 1, 15, 20, 1, 1, 2000, nil, nil, false, nil
      )
      assert_send_type(
        "(Float, nil, nil, nil, Integer, Integer, Integer, Integer, bool, String) -> Time",
        Time, method, 1.5, nil, nil, nil, 1, 2000, 6, 1, false, "UTC"
      )
      assert_send_type(
        "(String) -> Time",
        Time, method, "2000"
      )
      assert_send_type(
        "(Integer, Integer, String) -> Time",
        Time, method, 2000, 12, "15"
      )
      assert_send_type(
        "(Integer, Integer, Integer, String) -> Time",
        Time, method, 2000, 12, 1, "5"
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, String) -> Time",
        Time, method, 2000, 12, 1, 1, "8"
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, Integer, String) -> Time",
        Time, method, 2000, 12, 1, 1, 1, "8"
      )
      assert_send_type(
        "(String, String, String, String, String, String, String) -> Time",
        Time, method, "2000", "08", "08", "08", "08", "08", "500"
      )
      assert_send_type(
        "(ToInt, ToStr, ToInt, ToInt, ToInt, ToInt, ToInt) -> Time",
        Time, method, ToInt.new(2000), ToStr.new("aug"), ToInt.new(8), ToInt.new(8), ToInt.new(8), ToInt.new(8), ToInt.new(500)
      )
      assert_send_type(
        "(Integer, Integer, Integer, Integer, Integer, ToInt) -> Time",
        Time, method, 2000, 8, 8, 8, 8, ToInt.new(8)
      )
      assert_send_type(
        "(ToInt, nil, nil, nil, Integer, Integer, nil, nil, bool, nil) -> Time",
        Time, method, ToInt.new(8), nil, nil, nil, 1, 2000, nil, nil, false, nil
      )
      assert_send_type(
        "(String, String, String, String, String, String, Symbol, Symbol, Symbol, Symbol) -> Time",
        Time, method, "1", "15", "20", "1", "1", "2000", :ignored, :ignored, :ignored, :ignored
      )
    end
  end
end

class TimeInstanceTest < Test::Unit::TestCase
  include TestHelper
  testing "::Time"

  class Timezone
    def local_to_utc(time) = time - 3600
    def utc_to_local(time) = time + 3600
  end

  class UtcToLocalOnly
    def utc_to_local(time) = time + 3600
  end

  def test_getlocal
    assert_send_type "() -> Time",
                     Time.now, :getlocal
    assert_send_type "(String) -> Time",
                     Time.now, :getlocal, "+09:00"
    assert_send_type "(Integer) -> Time",
                     Time.now, :getlocal, 3600
    assert_send_type "(Rational) -> Time",
                     Time.now, :getlocal, 7201/2r
    assert_send_type "(Float) -> Time",
                     Time.now, :getlocal, 3600.5
    assert_send_type "(Time::_Timezone) -> Time",
                     Time.now, :getlocal, Timezone.new
    assert_send_type "(Time::_UtcToLocal) -> Time",
                     Time.now, :getlocal, UtcToLocalOnly.new
  end

  def test_localtime
    assert_send_type "() -> Time",
                     Time.now, :localtime
    assert_send_type "(String) -> Time",
                     Time.now, :localtime, "+09:00"
    assert_send_type "(Integer) -> Time",
                     Time.now, :localtime, 3600
    assert_send_type "(Rational) -> Time",
                     Time.now, :localtime, 7201/2r
    assert_send_type "(Float) -> Time",
                     Time.now, :localtime, 3600.5
    assert_send_type "(Time::_Timezone) -> Time",
                     Time.now, :localtime, Timezone.new
    assert_send_type "(Time::_UtcToLocal) -> Time",
                     Time.now, :localtime, UtcToLocalOnly.new
  end

  def test_to_a
    assert_send_type "() -> [ Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, bool, String ]",
                     Time.now, :to_a
    assert_send_type "() -> [ Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, bool, nil ]",
                     Time.now(in: 0), :to_a
  end

  def test_xmlschema
    assert_send_type "() -> String",
                    Time.now, :xmlschema
    assert_send_type "(Integer) -> String",
                    Time.now, :xmlschema, 3
    assert_send_type "(ToInt) -> String",
                    Time.now, :xmlschema, ToInt.new(3)
  end

  def test_zone
    assert_send_type "() -> String",
                     Time.now, :zone
    assert_send_type "() -> nil",
                     Time.now(in: 0), :zone
  end

  def test_utc_offset
    assert_send_type "() -> Integer",
                     Time.now(in: 32400), :utc_offset
    assert_send_type "() -> Rational",
                     Time.at(0, in: 1/2r), :utc_offset
  end

  def test_gmt_offset
    assert_send_type "() -> Integer",
                     Time.now(in: 32400), :gmt_offset
    assert_send_type "() -> Rational",
                     Time.at(0, in: 1/2r), :gmt_offset
  end

  def test_gmtoff
    assert_send_type "() -> Integer",
                     Time.now(in: 32400), :gmtoff
    assert_send_type "() -> Rational",
                     Time.at(0, in: 1/2r), :gmtoff
  end

  def test_deconstruct_keys
    assert_send_type "(nil) -> Hash[Symbol, Integer | Rational | bool | String | nil]",
                     Time.now, :deconstruct_keys, nil
    assert_send_type "(Array[Symbol]) -> Hash[Symbol, bool | nil]",
                     Time.now(in: 0), :deconstruct_keys, [:dst, :zone]
  end
end

class TimeInDateTest < Test::Unit::TestCase
  include TestHelper

  require "date"

  library "date"
  testing "::Time"

  def test_to_time
    assert_send_type "() -> Time", Time.now, :to_time
  end

  def test_to_date
    assert_send_type "() -> Date", Time.now, :to_date
  end

  def test_to_datetime
    assert_send_type "() -> DateTime", Time.now, :to_datetime
  end

  def test_strftime_implicit_conversions
    assert_send_type "(ToStr) -> String", Time.now, :strftime, ToStr.new("%Y")
  end
end
