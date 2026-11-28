# rubyWeather

A Ruby command-line weather utility using [wttr.in](https://github.com/chubin/wttr.in). It shows a terminal forecast or current conditions for a city without an API key.

![Excerpt of the rubyWeather terminal forecast for Mumbai](image.png)

## Setup

Use Ruby 3.4 and Bundler. The checked-in lockfile records the dependencies used for the CLI and tests.

```bash
git clone https://github.com/samrudhi-builds/rubyWeather.git
cd rubyWeather
gem install bundler -v 2.6.9
bundle install
```

## Usage

```bash
bundle exec ruby weather_scraper.rb Mumbai
bundle exec ruby weather_scraper.rb "New York" --json --debug
bundle exec ruby weather_scraper.rb --help
```

| Flag | Output |
| --- | --- |
| `--full` | Three-day terminal forecast. This is the default. |
| `--simple` | Compact current weather. |
| `--plain` | One line with current weather and wind. |
| `--custom` | Location, condition, temperature, wind, and humidity. |
| `--json` | A JSON object with current conditions, location, and forecast data from wttr.in. |
| `--debug` | The request URL on stderr. It can be used with any format. |
| `-h`, `--help` | Usage and available options. |

One output flag can be used per request. City names may contain spaces. Normal output goes to stdout. Usage errors exit with code 2, and request or response errors exit with code 1.

With `--json`, stdout is JSON only. This shortened example shows the shape of the response.

```json
{"current_condition":[{"temp_C":"26"}],"nearest_area":[{"areaName":[{"value":"Mumbai"}]}]}
```

Requests use HTTPS with certificate verification and connection and read timeouts. If certificate verification fails, update your system’s CA certificates.

## Tests

```bash
bundle exec ruby test/weather_cli_test.rb
```

The tests use sample responses and simulated failures, so they can run without contacting wttr.in.

## License

[MIT](LICENSE)
