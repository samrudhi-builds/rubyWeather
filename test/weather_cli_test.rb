require "minitest/autorun"
require "minitest/mock"
require "stringio"
require_relative "../weather_scraper"

class WeatherCLITest < Minitest::Test
  def invoke(*args, body: "New York: Clear +7°C", failure: nil)
    out = StringIO.new
    err = StringIO.new
    requests = []
    fetch = lambda do |url|
      requests << url
      raise failure if failure

      body
    end
    code = WeatherCLI.run(args, out: out, err: err, fetch: fetch)
    [code, out.string, err.string, requests]
  end

  def test_full_forecast_requests_the_terminal_format
    status, out, err, urls = invoke("New", "York", "--full", body: "Weather report: New York\nThree-day forecast\n")
    assert_equal 0, status
    assert_equal "Weather report: New York\nThree-day forecast\n", out
    assert_empty err
    assert_equal ["https://wttr.in/New%20York?T"], urls
  end

  def test_compact_formats
    {
      "--simple" => "3",
      "--plain" => "4",
      "--custom" => "%l: %c %t %w %h"
    }.each do |flag, format|
      status, out, err, urls = invoke("Mumbai", flag)
      assert_equal 0, status
      assert_equal "New York: Clear +7°C\n", out
      assert_empty err
      assert_equal [["format", format]], URI.decode_www_form(URI(urls.fetch(0)).query)
    end
  end

  def test_json_is_parseable_even_with_debug_requested
    weather = {"current_condition" => [{"temp_C" => "7"}], "nearest_area" => [{"areaName" => [{"value" => "New York"}]}]}
    status, out, err, urls = invoke("--debug", "New York", "--json", body: JSON.generate(weather))
    assert_equal 0, status
    assert_equal weather, JSON.parse(out)
    assert_match(%r{https://wttr\.in/New%20York\?format=j1}, err)
    assert_equal 1, urls.size
  end

  def test_help_and_usage_errors_do_not_contact_the_service
    assert_equal [0, true, "", []], invoke("--help").then { |status, out, err, urls| [status, out.include?("Usage:"), err, urls] }
    [[], ["--json"], ["Mumbai", "--jsooon"], ["Mumbai", "--full", "--json"]].each do |args|
      status, out, err, urls = invoke(*args)
      assert_equal 2, status
      assert_empty out
      assert_match(/Usage:/, err)
      assert_empty urls
    end
  end

  def test_bad_responses_fail_without_printing_to_stdout
    [
      ["--json", "<html>"],
      ["--json", '{"error":"weather unavailable"}'],
      ["--simple", "Unknown location"],
      ["--plain", "<html>Unexpected response</html>"],
      ["--custom", ""],
      ["--full", "<p>Missing the forecast</p>"]
    ].each do |flag, body|
      status, out, err, = invoke("Somewhere", flag, body: body)
      assert_equal 1, status
      assert_empty out
      refute_empty err
    end
  end

  def test_http_not_found_and_connection_failures
    status, out, err, = invoke("NoSuchCity", "--simple", failure: OpenURI::HTTPError.new("404 Not Found", Struct.new(:status).new(["404", "Not Found"])))
    assert_equal 1, status
    assert_empty out
    assert_match(/not found.*NoSuchCity/i, err)
    [Timeout::Error.new("read timeout"), SocketError.new("DNS lookup failed"), OpenSSL::SSL::SSLError.new("certificate verification failed")].each do |failure|
      status, out, err, = invoke("Mumbai", "--simple", failure: failure)
      assert_equal 1, status
      assert_empty out
      assert_includes err, failure.message
    end
  end

  def test_network_request_keeps_certificate_checks_and_sets_timeouts
    open = lambda do |url, options, &block|
      assert_equal "https://wttr.in/Mumbai", url
      refute_equal OpenSSL::SSL::VERIFY_NONE, options[:ssl_verify_mode]
      assert_match(/curl/, options.fetch("User-Agent"))
      assert_operator options.fetch(:open_timeout), :>, 0
      assert_operator options.fetch(:read_timeout), :>, 0
      block.call(StringIO.new("response"))
    end
    URI.stub(:open, open) do
      assert_equal "response", WeatherCLI.fetch_weather("https://wttr.in/Mumbai")
    end
  end
end
