require "json"
require "open-uri"
require "openssl"
require "optparse"
require "socket"
require "timeout"
require "uri"

module WeatherCLI
  FORMATS = {
    "full" => [nil, "Three-day terminal forecast"],
    "simple" => ["3", "Compact current conditions"],
    "plain" => ["4", "Current conditions with wind"],
    "custom" => ["%l: %c %t %w %h", "Location, conditions, temperature, wind, and humidity"],
    "json" => ["j1", "Structured current conditions and forecast"]
  }.freeze

  class InvalidResponse < StandardError; end

  module_function

  def fetch_weather(url)
    URI.open(url, "User-Agent" => "curl/8.0 rubyWeather",
                  open_timeout: 5, read_timeout: 10) { |response| response.read }
  end

  def run(argv, out: $stdout, err: $stderr, fetch: method(:fetch_weather))
    format = nil
    debug = false
    help = false
    options = OptionParser.new do |parser|
      parser.banner = "Usage: ruby weather_scraper.rb <city> [options]"
      FORMATS.each do |name, (_, description)|
        parser.on("--#{name}", description) do
          if format && format != name
            raise OptionParser::InvalidArgument, "choose one output format"
          end

          format = name
        end
      end
      parser.on("--debug", "Write request details to stderr") { debug = true }
      parser.on("-h", "--help", "Show this help") { help = true }
    end

    city = options.parse(argv).join(" ").strip
    if help
      out.puts options
      return 0
    end
    raise OptionParser::MissingArgument, "city" if city.empty?

    format ||= "full"
    url = URI::HTTPS.build(host: "wttr.in", path: "/#{URI.encode_www_form_component(city).gsub("+", "%20")}")
    query, = FORMATS.fetch(format)
    url.query = query ? URI.encode_www_form(format: query) : "T"
    err.puts "Fetching #{url}" if debug
    out.puts format_output(fetch.call(url.to_s), format)
    0
  rescue OptionParser::ParseError => error
    err.puts "#{error.message}\n#{options}"
    2
  rescue OpenURI::HTTPError => error
    status = error.io.status.first
    message = status == "404" ? "Weather not found for #{city.inspect}." : "wttr.in returned HTTP #{status}."
    err.puts message
    1
  rescue JSON::ParserError
    err.puts "wttr.in returned invalid JSON."
    1
  rescue InvalidResponse, Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, IOError => error
    err.puts "Weather request failed: #{error.message}"
    1
  end

  def format_output(body, format)
    if format == "json"
      data = JSON.parse(body)
      unless data.is_a?(Hash) && %w[current_condition nearest_area].all? { |key| Array(data[key]).first.is_a?(Hash) }
        raise InvalidResponse, "wttr.in did not return weather data."
      end

      return JSON.generate(data)
    end

    body = body.strip
    raise InvalidResponse, "wttr.in returned an unexpected page." if body.start_with?("<")
    if body.empty? || body.match?(/\A(?:unknown location|location not found|unable to find)\b/i)
      raise InvalidResponse, "wttr.in did not return weather data for that location."
    end

    body
  end
end

exit WeatherCLI.run(ARGV) if $PROGRAM_NAME == __FILE__
