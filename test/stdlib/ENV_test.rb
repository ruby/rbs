require_relative "test_helper"

# Instantiate the pseudo class
module RBS
  module Unnamed
    ENVClass = ENV.class
  end
end

class ENVTest < Test::Unit::TestCase
  include TestHelper

  testing "::RBS::Unnamed::ENVClass"

  def test_get
    assert_send_type "(String) -> String?",
                     ENV, :[], "HOME"
  end

  def test_set
    assert_send_type "(String, String?) -> String?",
                     ENV, :[]=, "ENVTest", "Case"
    assert_send_type "(String, String?) -> String?",
                     ENV, :[]=, "ENVTest", nil
  end

  def test_fetch
    assert_send_type "(String name, Symbol default) -> Symbol",
                     ENV, :fetch, "ENVTest", :default
  end

  def test_fetch_values
    if_ruby("4.1"..) do
      ENV["ENVTest"] = "value"

      assert_send_type "(*String) -> Array[String]",
                       ENV, :fetch_values, "ENVTest", "ENVTest"
      assert_send_type "(*String) { (String) -> Symbol } -> Array[String | Symbol]",
                       ENV, :fetch_values, "ENVTest", "ENVTestNoSuchKey" do :default end
    ensure
      ENV.delete("ENVTest")
    end
  end
end
