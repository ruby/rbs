require_relative "test_helper"
require "net/http"
require "socket"
require "uri"

module WithServer
  class Server
    attr_reader :uri

    def initialize(host)
      @server = TCPServer.open(host, 0)
      @uri = URI("http://#{host}:#{@server.local_address.ip_port}")
      @thread = Thread.new do
        loop do
          s = @server.accept

          content_length = nil
          while line = s.gets
            if line.start_with?('Content-Length:')
              content_length = line.split(':', 2)[1].strip.to_i
            end
            break if line == "\r\n"
          end
          if content_length
            s.read(content_length)
          end

          begin
            s.write "HTTP/1.1 200 OK\r\n\r\n"
          ensure
            s.close
          end
        end
      end
    end

    def finish
      @thread.kill
      @server.close
    end
  end

  def with_server(host)
    server = Server.new(host)

    res = nil
    begin
      res = yield server.uri
    ensure
      server.finish
    end

    res
  end
end

class NetSingletonTest < Test::Unit::TestCase
  include TestHelper
  include WithServer

  library "net-http", "uri"
  testing "singleton(::Net::HTTP)"

  def test_get
    $stdout = StringIO.new
    with_server("localhost") do |uri|
      assert_send_type "(URI::Generic) -> nil",
                       Net::HTTP, :get_print, uri
      assert_send_type "(String, String, Integer) -> nil",
                       Net::HTTP, :get_print, uri.host, "/en", uri.port
      assert_send_type "(URI::Generic, Hash[String, String]) -> nil",
                       Net::HTTP, :get_print, uri, { "Accept" => "text/html" }
      assert_send_type "(URI::Generic, Hash[Symbol, String]) -> nil",
                       Net::HTTP, :get_print, uri, { Accept: "text/html" }
      assert_send_type "(URI::Generic) -> String",
                       Net::HTTP, :get, uri
      assert_send_type "(String, String, Integer) -> String",
                       Net::HTTP, :get, uri.host, "/en", uri.port
      assert_send_type "(URI::Generic, Hash[String, String]) -> String",
                       Net::HTTP, :get, uri, { "Accept" => "text/html" }
      assert_send_type "(URI::Generic, Hash[Symbol, String]) -> String",
                       Net::HTTP, :get, uri, { Accept: "text/html" }
      assert_send_type "(URI::Generic) -> Net::HTTPResponse",
                       Net::HTTP, :get_response, uri
      assert_send_type "(String, String, Integer) -> Net::HTTPResponse",
                       Net::HTTP, :get_response, uri.host, "/en", uri.port
      assert_send_type "(URI::Generic, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP, :get_response, uri, { "Accept" => "text/html" }
      assert_send_type "(URI::Generic, Hash[Symbol, String]) -> Net::HTTPResponse",
                       Net::HTTP, :get_response, uri, { Accept: "text/html" }
    end
  ensure
    $stdout = STDOUT
  end

  def test_post
    with_server("localhost") do |uri|
      assert_send_type "(URI, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP, :post, uri, { "q" => "ruby", "max" => "50" }.to_json, "Content-Type" => "application/json"
      assert_send_type "(URI, String, Hash[Symbol, String]) -> Net::HTTPResponse",
                       Net::HTTP, :post, uri, { "q" => "ruby", "max" => "50" }.to_json, "Content-Type": "application/json"
      assert_send_type "(URI, Hash[String, Symbol]) -> Net::HTTPResponse",
                       Net::HTTP, :post_form, uri, { "q" => :ruby, "max" => :max }
    end
  end

  def test_new
    assert_send_type "(String, Integer, nil, nil, nil, nil, nil) -> Net::HTTP",
                     Net::HTTP, :new, 'www.ruby-lang.org', 80, nil, nil, nil, nil, nil
  end

  def test_new_with_p_use_ssl
    assert_send_type "(String, Integer, String, Integer, nil, nil, nil, bool) -> Net::HTTP",
                     Net::HTTP, :new, 'www.ruby-lang.org', 80, 'proxy.example.com', 8080, nil, nil, nil, true
  end

  def test_put
    with_server("localhost") do |uri|
      assert_send_type "(URI::Generic, String) -> Net::HTTPResponse",
                       Net::HTTP, :put, uri, "data"
      assert_send_type "(URI::Generic, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP, :put, uri, "data", { "Content-Type" => "text/plain" }
    end
  end

  def test_default_configuration
    config = Net::HTTP.default_configuration
    assert_send_type "() -> nil",
                     Net::HTTP, :default_configuration
    assert_send_type "(Hash[Symbol, untyped]) -> Hash[Symbol, untyped]",
                     Net::HTTP, :default_configuration=, { read_timeout: 30 }
    assert_send_type "() -> Hash[Symbol, untyped]",
                     Net::HTTP, :default_configuration
    assert_send_type "(nil) -> nil",
                     Net::HTTP, :default_configuration=, nil
  ensure
    Net::HTTP.default_configuration = config
  end

  def test_Proxy
    assert_send_type "(String, Integer, nil, nil, bool) -> untyped",
                     Net::HTTP, :Proxy, 'proxy.example.com', 8080, nil, nil, true
    assert_send_type "() -> untyped",
                     Net::HTTP, :proxy_use_ssl
    assert_send_type "() -> untyped",
                     Net::HTTP::Proxy('proxy.example.com', 8080, nil, nil, true), :proxy_use_ssl
  end

  def test_alias_constants
    assert_const_type "singleton(Net::HTTPFound)", "Net::HTTPMovedTemporarily"
    assert_const_type "singleton(Net::HTTPRequestTimeout)", "Net::HTTPRequestTimeOut"
    assert_const_type "singleton(Net::HTTPPayloadTooLarge)", "Net::HTTPRequestEntityTooLarge"
    assert_const_type "singleton(Net::HTTPURITooLong)", "Net::HTTPRequestURITooLong"
    assert_const_type "singleton(Net::HTTPURITooLong)", "Net::HTTPRequestURITooLarge"
    assert_const_type "singleton(Net::HTTPRangeNotSatisfiable)", "Net::HTTPRequestedRangeNotSatisfiable"
    assert_const_type "singleton(Net::HTTPGatewayTimeout)", "Net::HTTPGatewayTimeOut"
  end

  def test_HTTPSession
    deprecated = Warning[:deprecated]
    Warning[:deprecated] = false
    assert_const_type "singleton(Net::HTTP)", "Net::HTTPSession"
  ensure
    Warning[:deprecated] = deprecated
  end

  def test_header_constants
    assert_const_type "Integer", "Net::HTTPHeader::MAX_KEY_LENGTH"
    assert_const_type "Integer", "Net::HTTPHeader::MAX_FIELD_LENGTH"
  end

  def test_start
    assert_send_type "(String, Integer) -> Net::HTTP",
                     Net::HTTP, :start, 'www.ruby-lang.org', 80
    assert_send_type "(String, Integer, use_ssl: bool) -> Net::HTTP",
                     Net::HTTP, :start, 'www.ruby-lang.org', 443, use_ssl: true
    assert_send_type "(String, Integer) { (Net::HTTP) -> untyped } -> untyped",
                     Net::HTTP, :start, 'www.ruby-lang.org', 80 do |net_http| net_http.class end
    assert_send_type "(String, Integer, use_ssl: bool) { (Net::HTTP) -> untyped } -> untyped",
                     Net::HTTP, :start, 'www.ruby-lang.org', 443, use_ssl: true do |net_http| net_http.class end

    assert_send_type(
      "(String, Integer, nil, nil, nil, nil, Hash[Symbol, untyped]) { (Net::HTTP) -> Class } -> Class",
      Net::HTTP, :start, 'www.ruby-lang.org', 443, nil, nil, nil, nil, { use_ssl: true }, &->(net_http) { net_http.class }
    )
   end
end

class NetInstanceTest < Test::Unit::TestCase
  include TestHelper
  include WithServer

  library "net-http", "uri"
  testing "::Net::HTTP"

  # Net::HTTP.new doesn't connect, so no server is needed until #start.
  def new_http
    Net::HTTP.new("localhost", 80)
  end

  def test_inspect
    assert_send_type "() -> String",
                     new_http, :inspect
  end

  def test_set_debug_output
    assert_send_type "(IO) -> void",
                     new_http, :set_debug_output, $stderr
  end

  def test_address
    assert_send_type "() -> String",
                     new_http, :address
  end

  def test_port
    assert_send_type "() -> Integer",
                     new_http, :port
  end

  def test_ipaddr
    assert_send_type "() -> nil",
                     new_http, :ipaddr
    assert_send_type "(String) -> void",
                     new_http, :ipaddr=, ('127.0.0.1')
  end

  def test_open_timeout
    assert_send_type "() -> Integer",
                     new_http, :open_timeout
  end

  def test_read_timeout
    assert_send_type "() -> Integer",
                     new_http, :read_timeout
    assert_send_type "(Integer) -> void",
                     new_http, :read_timeout=, 10
  end

  def test_write_timeout
    assert_send_type "() -> Integer",
                     new_http, :write_timeout
    assert_send_type "(Integer) -> void",
                     new_http, :write_timeout=, 10
  end

  def test_continue_timeout
    assert_send_type "() -> nil",
                     new_http, :continue_timeout
    assert_send_type "(Integer) -> void",
                     new_http, :continue_timeout=, 10
  end

  def test_max_retries
    assert_send_type "() -> Integer",
                     new_http, :max_retries
    assert_send_type "(Integer) -> void",
                     new_http, :max_retries=, 10
  end

  def test_keep_alive_timeout
    assert_send_type "() -> Integer",
                     new_http, :keep_alive_timeout
  end

  def test_started_?
    assert_send_type "() -> bool",
                     new_http, :started?
    assert_send_type "() -> bool",
                     new_http, :active?
  end

  def test_use_ssl
    assert_send_type "() -> bool",
                     new_http, :use_ssl?
    assert_send_type "(bool) -> void",
                     new_http, :use_ssl=, true
  end

  def test_start
    with_server("localhost") do |uri|
      assert_send_type "() { (Net::HTTP) -> untyped } -> untyped",
                       Net::HTTP.new(uri.host, uri.port), :start do |net_http| net_http.class end

      http = Net::HTTP.new(uri.host, uri.port)
      begin
        assert_send_type "() -> Net::HTTP",
                         http, :start
      ensure
        http.finish if http.started?
      end
    end
  end

  def test_proxy
    assert_send_type "() -> bool",
                     new_http, :proxy?
    assert_send_type "() -> bool",
                     new_http, :proxy_from_env?
    assert_send_type "() -> nil",
                     new_http, :proxy_uri
    assert_send_type "() -> nil",
                     new_http, :proxy_address
    assert_send_type "() -> nil",
                     new_http, :proxy_port
    assert_send_type "() -> nil",
                     new_http, :proxyaddr
    assert_send_type "() -> nil",
                     new_http, :proxyport
    assert_send_type "() -> nil",
                     new_http, :proxy_user
    assert_send_type "() -> nil",
                     new_http, :proxy_pass
  end

  def test_proxy_use_ssl=
    assert_send_type "(bool) -> bool",
                     new_http, :proxy_use_ssl=, true
    assert_send_type "(nil) -> nil",
                     new_http, :proxy_use_ssl=, nil
  end

  def test_response_body_encoding
    assert_send_type "() -> bool",
                     new_http, :response_body_encoding
    assert_send_type "(Encoding) -> Encoding",
                     new_http, :response_body_encoding=, Encoding::UTF_8
    assert_send_type "(String) -> Encoding",
                     new_http, :response_body_encoding=, "UTF-8"
    assert_send_type "(bool) -> bool",
                     new_http, :response_body_encoding=, true
    assert_send_type "(nil) -> nil",
                     new_http, :response_body_encoding=, nil
    http = new_http
    http.response_body_encoding = "UTF-8"
    assert_send_type "() -> Encoding",
                     http, :response_body_encoding
  end

  def test_ignore_eof
    assert_send_type "() -> bool",
                     new_http, :ignore_eof
    assert_send_type "(bool) -> bool",
                     new_http, :ignore_eof=, false
  end

  def test_http_verbs
    with_server("localhost") do |uri|
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get, "/en"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get, "/en", { "Accept" => "text/html" }
      assert_send_type "(String, Hash[Symbol, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get, "/en", { Accept: "text/html" }
      assert_send_type "(String) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get, "/en" do |string| string end
      assert_send_type "(String, Hash[String, String]) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get, "/en", { "Accept" => "text/html" } do |string| string end
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :head, "/en"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :head, "/en", { "Accept" => "text/html" }
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post, "/api/users", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post, "/api/users", "name=morpheus&job=leader" do |string| string end
      assert_send_type "(String, String, Hash[String, String]) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" } do |string| string end
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :patch, "/api/users/2", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :patch, "/api/users/2", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :patch, "/api/users/2", "name=morpheus&job=leader" do |string| string end
      assert_send_type "(String, String, Hash[String, String]) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :patch, "/api/users/2", "name=morpheus&job=leader", { "Accept" => "application/json" } do |string| string end
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :put, "/api/users/users/2", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :put, "/api/users/users/2", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :proppatch, "/api/users/users/2", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :proppatch, "/api/users/users/2", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :lock, "/api/users/users/2", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :lock, "/api/users/users/2", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :unlock, "/api/users/users/2", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :unlock, "/api/users/users/2", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :delete, "/api/users/users/2"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :delete, "/api/users/users/2", { "Accept" => "application/json" }
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :move, "/api/users/users/2"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :move, "/api/users/users/2", { "Accept" => "application/json" }
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :copy, "/api/users/users/2"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :copy, "/api/users/users/2", { "Accept" => "application/json" }
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :mkcol, "/api/users/users/2"
      assert_send_type "(String, nil, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :mkcol, "/api/users/users/2", nil, { "Accept" => "application/json" }
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :trace, "/api/users/users/2"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :trace, "/api/users/users/2", { "Accept" => "application/json" }
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_get, "/en"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_get, "/en", { "Accept" => "text/html" }
      assert_send_type "(String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_get, "/en" do |response| response end
      assert_send_type "(String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_get, "/en", { "Accept" => "text/html" } do |response| response end
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_head, "/en"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_head, "/en", { "Accept" => "text/html" }
      assert_send_type "(String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_head, "/en" do |response| response end
      assert_send_type "(String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_head, "/en", { "Accept" => "text/html" } do |response| response end
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_post, "/api/users", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_post, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_post, "/api/users", "name=morpheus&job=leader" do |response| response end
      assert_send_type "(String, String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_post, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" } do |response| response end
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_put, "/api/users", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_put, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_put, "/api/users", "name=morpheus&job=leader" do |response| response end
      assert_send_type "(String, String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_put, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" } do |response| response end
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get2, "/en"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get2, "/en", { "Accept" => "text/html" }
      assert_send_type "(String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get2, "/en" do |response| response end
      assert_send_type "(String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :get2, "/en", { "Accept" => "text/html" } do |response| response end
      assert_send_type "(String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :head2, "/en"
      assert_send_type "(String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :head2, "/en", { "Accept" => "text/html" }
      assert_send_type "(String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :head2, "/en" do |response| response end
      assert_send_type "(String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :head2, "/en", { "Accept" => "text/html" } do |response| response end
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post2, "/api/users", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post2, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post2, "/api/users", "name=morpheus&job=leader" do |response| response end
      assert_send_type "(String, String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :post2, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" } do |response| response end
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :put2, "/api/users", "name=morpheus&job=leader"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :put2, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :put2, "/api/users", "name=morpheus&job=leader" do |response| response end
      assert_send_type "(String, String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :put2, "/api/users", "name=morpheus&job=leader", { "Accept" => "application/json" } do |response| response end
    end
  end

  def test_query
    omit "Net::HTTP#query is not available" unless Net::HTTP.method_defined?(:query)

    with_server("localhost") do |uri|
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :query, "/api/users", "name=morpheus"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :query, "/api/users", "name=morpheus", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :query, "/api/users", "name=morpheus" do |string| string end
      assert_send_type "(String, String, Hash[String, String]) { (String) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :query, "/api/users", "name=morpheus", { "Accept" => "application/json" } do |string| string end
    end
  end

  def test_request_query
    omit "Net::HTTP#request_query is not available" unless Net::HTTP.method_defined?(:request_query)

    with_server("localhost") do |uri|
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_query, "/api/users", "name=morpheus"
      assert_send_type "(String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_query, "/api/users", "name=morpheus", { "Accept" => "application/json" }
      assert_send_type "(String, String) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_query, "/api/users", "name=morpheus" do |response| response end
      assert_send_type "(String, String, Hash[String, String]) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start("localhost", uri.port), :request_query, "/api/users", "name=morpheus", { "Accept" => "application/json" } do |response| response end
    end
  end

  def test_request
    with_server("localhost") do |uri|
      assert_send_type "(String, String) -> Net::HTTPResponse",
                       Net::HTTP.start(uri.host, uri.port), :send_request, "GET", "api/users"
      assert_send_type "(String, String, String, Hash[String, String]) -> Net::HTTPResponse",
                       Net::HTTP.start(uri.host, uri.port), :send_request, "POST", "api/users", "name=morpheus&job=leader", { "Accept" => "application/json" }
      assert_send_type "(Net::HTTPRequest) -> Net::HTTPResponse",
                       Net::HTTP.start(uri.host, uri.port), :request, Net::HTTP::Get.new(uri)
      assert_send_type "(Net::HTTPRequest) { (Net::HTTPResponse) -> untyped } -> Net::HTTPResponse",
                       Net::HTTP.start(uri.host, uri.port), :request, Net::HTTP::Get.new(uri) do |response| response.body end
    end
  end
end

class TestHTTPRequest < Test::Unit::TestCase
  include TestHelper
  include WithServer

  library "net-http", "uri"
  testing "::Net::HTTPRequest"

  def test_inspect
    assert_send_type "() -> String",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :inspect
  end

  def test_attr_readers
    assert_send_type "() -> String",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :method
    assert_send_type "() -> String",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :path
    assert_send_type "() -> URI::Generic",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :uri
    assert_send_type "() -> bool",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :decode_content
  end

  def test_body
    assert_send_type "() -> bool",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :request_body_permitted?
    assert_send_type "() -> bool",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :response_body_permitted?
    assert_send_type "() -> bool",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :body_exist?
    assert_send_type "() -> nil",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :body
    assert_send_type "(String) -> void",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :body=, "Body of the request"
    assert_send_type "() -> nil",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :body_stream
    assert_send_type "(untyped) -> untyped",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :body_stream=, "Pass any stream"
  end

  def test_manipulation_of_headers
    with_server("localhost") do |uri|
      assert_send_type "(String) -> nil",
                       Net::HTTP::Get.new(uri), :[], "Content-Type"
      assert_send_type "(String, untyped) -> void",
                       Net::HTTP::Get.new(uri), :[]=, "Content-Type", "application/json"
      assert_send_type "(String, untyped) -> void",
                       Net::HTTP::Get.new(uri), :add_field, "Content-Type", "application/json"
      assert_send_type "(String) -> nil",
                       Net::HTTP.start(uri.host, uri.port).request_get("/en"), :get_fields, "Set-Cookie"
      assert_send_type "(String) { (String) -> String } -> String",
                       Net::HTTP.start(uri.host, uri.port).request_get("/en"), :fetch, "Set-Cookie" do |val| val end
      assert_send_type "(String) -> nil",
                       Net::HTTP.start(uri.host, uri.port).request_get("/en"), :delete, "Set-Cookie"
      assert_send_type "(String) -> bool",
                       Net::HTTP::Get.new(uri), :key?, "Set-Cookie"
      assert_send_type "() -> nil",
                       Net::HTTP::Get.new(uri), :range
      assert_send_type "(Range[Integer]) -> Range[Integer]",
                       Net::HTTP::Get.new(uri), :set_range, 0..1023
      assert_send_type "(Numeric, Integer) -> Range[Integer]",
                       Net::HTTP::Get.new(uri), :set_range, 0, 1023
      assert_send_type "(Range[Integer]) -> Range[Integer]",
                       Net::HTTP::Get.new(uri), :range=, 0..1023
      assert_send_type "(Numeric, Integer) -> Range[Integer]",
                       Net::HTTP::Get.new(uri), :range=, 0, 1023
      assert_send_type "() -> nil",
                       Net::HTTP::Get.new(uri), :content_length
      assert_send_type "(Integer) -> void",
                       Net::HTTP::Get.new(uri), :content_length=, 1023
      assert_send_type "() -> nil",
                       Net::HTTP::Get.new(uri), :content_range
      assert_send_type "() -> bool",
                       Net::HTTP::Get.new(uri), :chunked?
      assert_send_type "() -> nil",
                       Net::HTTP::Get.new(uri), :range_length
      assert_send_type "() -> nil",
                       Net::HTTP::Get.new(uri), :content_type
      assert_send_type "() -> nil",
                       Net::HTTP::Get.new(uri), :main_type
      assert_send_type "() -> nil",
                       Net::HTTP::Get.new(uri), :sub_type
      assert_send_type "() -> Hash[untyped, untyped]",
                       Net::HTTP::Get.new(uri), :type_params
      assert_send_type "(String) -> void",
                       Net::HTTP::Get.new(uri), :set_content_type, "text/html"
      assert_send_type "(String, Hash[untyped, untyped]) -> void",
                       Net::HTTP::Get.new(uri), :set_content_type, "text/html", { "charset" => "iso-8859-1" }
      assert_send_type "(String) -> void",
                       Net::HTTP::Get.new(uri), :content_type=, "text/html"
      assert_send_type "(String, Hash[untyped, untyped]) -> void",
                       Net::HTTP::Get.new(uri), :content_type=, "text/html", { "charset" => "iso-8859-1" }
      assert_send_type "(Hash[untyped, untyped]) -> void",
                       Net::HTTP::Get.new(uri), :set_form_data, { "q" => "ruby", "lang" => "en" }
      assert_send_type "(Hash[untyped, untyped], String) -> void",
                       Net::HTTP::Get.new(uri), :set_form_data, { "q" => "ruby", "lang" => "en" }, "&"
      assert_send_type "(Hash[untyped, untyped]) -> void",
                       Net::HTTP::Get.new(uri), :form_data=, { "q" => "ruby", "lang" => "en" }
      assert_send_type "(Hash[untyped, untyped], String) -> void",
                       Net::HTTP::Get.new(uri), :form_data=, { "q" => "ruby", "lang" => "en" }, "&"
      assert_send_type "(Hash[untyped, untyped]) -> void",
                       Net::HTTP::Get.new(uri), :set_form, { "q" => "ruby", "lang" => "en" }
      assert_send_type "(Hash[untyped, untyped], String, Hash[untyped, untyped]) -> void",
                       Net::HTTP::Get.new(uri), :set_form, { "q" => "ruby", "lang" => "en" }, "multipart/form-data", { charset: "UTF-8" }
      assert_send_type "(String account, String password) -> void",
                       Net::HTTP::Get.new(uri), :basic_auth, "username", "password"
      assert_send_type "(String account, String password) -> void",
                       Net::HTTP::Get.new(uri), :proxy_basic_auth, "username", "password"
      assert_send_type "() -> bool",
                       Net::HTTP::Get.new(uri), :connection_close?
      assert_send_type "() -> bool",
                       Net::HTTP::Get.new(uri), :connection_keep_alive?
    end
  end

  def test_iteration_on_headers
    assert_send_type "() { (String, String) -> untyped } -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_header do |str, array| "#{str} #{array}" end
    assert_send_type "() -> Enumerator[[String, String], Hash[String, Array[String]]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_header
    assert_send_type "() { (String, String) -> untyped } -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each do |str, array| "#{str} #{array}" end
    assert_send_type "() -> Enumerator[[String, String], Hash[String, Array[String]]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each
    assert_send_type "() { (String) -> untyped } -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_name do |str| str end
    assert_send_type "() -> Enumerator[String, Hash[String, Array[String]]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_name
    assert_send_type "() { (String) -> untyped } -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_key do |str| str end
    assert_send_type "() -> Enumerator[String, Hash[String, Array[String]]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_key
    assert_send_type "() { (String) -> untyped } -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_value do |arr| arr end
    assert_send_type "() -> Enumerator[String, Hash[String, Array[String]]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_value
    assert_send_type "() -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :to_hash
    assert_send_type "() { (String, String) -> untyped } -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_capitalized do |str_1, str_2| "#{str_1} #{str_2}" end
    assert_send_type "() -> Enumerator[[String, String], Hash[String, Array[String]]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :each_capitalized
    assert_send_type "() { (String, String) -> untyped } -> Hash[String, Array[String]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :canonical_each do |str_1, str_2| "#{str_1} #{str_2}" end
    assert_send_type "() -> Enumerator[[String, String], Hash[String, Array[String]]]",
                     Net::HTTP::Get.new(URI('https://www.ruby-lang.org')), :canonical_each
  end
end

class NetHTTPQuerySingletonTest < Test::Unit::TestCase
  include TestHelper

  library "net-http", "uri"
  testing "singleton(::Net::HTTP::Query)"

  def setup
    super
    omit "Net::HTTP::Query is not available" unless defined?(Net::HTTP::Query)
  end

  def test_constants
    assert_const_type "String", "Net::HTTP::Query::METHOD"
    assert_const_type "bool", "Net::HTTP::Query::REQUEST_HAS_BODY"
    assert_const_type "bool", "Net::HTTP::Query::RESPONSE_HAS_BODY"
  end

  def test_new
    assert_send_type "(URI::Generic) -> Net::HTTP::Query",
                     Net::HTTP::Query, :new, URI("http://example.com/posts")
    assert_send_type "(String, Hash[String, String]) -> Net::HTTP::Query",
                     Net::HTTP::Query, :new, "/posts", { "Content-Type" => "application/json" }
  end
end

class TestSingletonNetHTTPResponse < Test::Unit::TestCase
  include TestHelper

  library "net-http", "uri"
  testing "singleton(::Net::HTTPResponse)"

  def test_body_permitted_?
    assert_send_type "() -> bool",
                     Net::HTTPSuccess, :body_permitted?
  end

  def test_max_informational_responses
    omit "Net::HTTPResponse::MAX_INFORMATIONAL_RESPONSES is not available" unless defined?(Net::HTTPResponse::MAX_INFORMATIONAL_RESPONSES)

    assert_const_type "Integer", "Net::HTTPResponse::MAX_INFORMATIONAL_RESPONSES"
  end

  def test_max_response_header_length
    omit "Net::HTTPResponse::MAX_RESPONSE_HEADER_LENGTH is not available" unless defined?(Net::HTTPResponse::MAX_RESPONSE_HEADER_LENGTH)

    assert_const_type "Integer", "Net::HTTPResponse::MAX_RESPONSE_HEADER_LENGTH"
  end
end

class TestInstanceNetHTTPResponse < Test::Unit::TestCase
  include TestHelper

  library "net-http", "uri"
  testing "::Net::HTTPResponse"

  class Foo
    extend WithServer

    def self.success
      with_server("localhost") do |uri|
        Net::HTTP.get_response(uri)
      end
    end
  end

  def test_attr_readers
    assert_send_type "() -> String",
                     Foo.success, :http_version
    assert_send_type "() -> String",
                     Foo.success, :code
    assert_send_type "() -> String",
                     Foo.success, :message
    assert_send_type "() -> String",
                     Foo.success, :msg
    assert_send_type "() -> URI::Generic",
                     Foo.success, :uri
    assert_send_type "() -> bool",
                     Foo.success, :decode_content
  end

  def test_manipulation_function
    assert_send_type "() -> String",
                     Foo.success, :inspect
    assert_send_type "() -> untyped",
                     Foo.success, :code_type
    assert_send_type "() -> nil",
                     Foo.success, :value
    assert_send_type "(URI::Generic) -> void",
                     Foo.success, :uri=, URI('https://reqres.in')
    # assert_send_type "() { (String) -> untyped } -> String",
    #                  Net::HTTP.start('reqres.in', 443, use_ssl: true).request_get('/api/users'), :read_body do |str| str end
    # assert_send_type "() -> String",
    #                  Net::HTTP.start('reqres.in', 443, use_ssl: true).request_get('/api/users'), :read_body
    assert_send_type "() -> String",
                     Foo.success, :body
    assert_send_type "(untyped) -> void",
                     Foo.success, :body=, "Body"
    assert_send_type "() -> String",
                     Foo.success, :entity
  end

  def test_body_encoding
    res = Net::HTTPOK.new("1.1", "200", "OK")
    assert_send_type "() -> bool",
                     res, :body_encoding
    assert_send_type "(Encoding) -> Encoding",
                     res, :body_encoding=, Encoding::UTF_8
    assert_send_type "(String) -> Encoding",
                     res, :body_encoding=, "UTF-8"
    assert_send_type "() -> Encoding",
                     res, :body_encoding
    assert_send_type "(bool) -> bool",
                     res, :body_encoding=, true
    assert_send_type "(nil) -> nil",
                     res, :body_encoding=, nil
  end

  def test_ignore_eof
    res = Net::HTTPOK.new("1.1", "200", "OK")
    assert_send_type "() -> bool",
                     res, :ignore_eof
    assert_send_type "(bool) -> bool",
                     res, :ignore_eof=, false
  end

  def test_error_type
    assert_send_type "() -> singleton(Net::HTTPClientException)",
                     Net::HTTPNotFound.new("1.1", "404", "Not Found"), :error_type
  end
end
