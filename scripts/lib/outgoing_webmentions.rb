require "cgi"
require "fileutils"
require "net/http"
require "time"
require "uri"
require "yaml"

module OutgoingWebmentions
  USER_AGENT = "lesserraptor-blog-webmentions/1.0".freeze
  MAX_REDIRECTS = 5
  MAX_BODY_BYTES = 2_000_000
  OPEN_TIMEOUT = 10
  READ_TIMEOUT = 20
  RETRY_INTERVAL = 7 * 24 * 60 * 60
  TERMINAL_STATUSES = %w[seeded sent rejected no_endpoint].freeze
  STATE_HEADER = <<~HEADER.freeze
    # Outgoing Webmention delivery state.
    # Maintained by scripts/send_webmentions.rb.
    # status: seeded (present before auto-send), sent, no_endpoint, rejected, or failed (retried later)
  HEADER

  class FetchError < StandardError
    attr_reader :retryable

    def initialize(message, retryable:)
      super(message)
      @retryable = retryable
    end
  end

  module_function

  def extract_entries(site_dir, allowed_sources: nil)
    raise "Site directory not found: #{site_dir} (build the site first)" unless Dir.exist?(site_dir)

    allowed = allowed_sources ? allowed_sources.to_h { |url| [url, true] } : nil
    entries = []

    Dir.glob(File.join(site_dir, "**", "*.html")).sort.each do |path|
      html = File.read(path, encoding: "UTF-8")
      next unless html.include?("h-entry")

      source = canonical_url(html)
      next if source.nil?
      next if allowed && !allowed[source]

      targets = entry_targets(html, source)
      entries << { "source" => source, "targets" => targets } unless targets.empty?
    end

    entries
  end

  def canonical_url(html)
    html.to_s.scan(/<link\b[^>]*>/i).each do |tag|
      attrs = parse_attributes(tag)
      next unless rel_tokens(attrs["rel"]).include?("canonical")

      url = http_url(attrs["href"])
      return url if url
    end
    nil
  end

  def entry_targets(html, source_url)
    article = html.to_s.scan(/<article\b[^>]*>.*?<\/article>/mi).find do |block|
      opening = block[/\A<article\b[^>]*>/mi].to_s
      classes = parse_attributes(opening)["class"].to_s.downcase.split(/\s+/)
      classes.include?("h-entry")
    end
    return [] unless article

    source_host = URI.parse(source_url).host.to_s.downcase
    targets = []

    article.scan(/<a\b[^>]*>/i).each do |tag|
      target = resolve_http_url(parse_attributes(tag)["href"], source_url)
      next unless target
      next if URI.parse(target).host.to_s.downcase == source_host
      next if targets.include?(target)

      targets << target
    end

    targets
  end

  def discover_endpoint(target_url)
    final_url, response = get_with_redirects(target_url)
    body = response.body.to_s
    body = body.byteslice(0, MAX_BODY_BYTES) if body.bytesize > MAX_BODY_BYTES

    response.get_fields("link").to_a.each do |header|
      endpoint = link_header_endpoints(header, final_url).first
      return endpoint if endpoint
    end

    html_endpoint(body, final_url)
  end

  def send_webmention(endpoint, source, target)
    current = http_url(endpoint)
    raise FetchError.new("Invalid Webmention endpoint: #{endpoint.inspect}", retryable: false) unless current

    redirects = 0
    loop do
      response = post_form(URI.parse(current), source, target)
      if response.is_a?(Net::HTTPRedirection) && response["location"] && redirects < MAX_REDIRECTS
        next_url = resolve_http_url(response["location"], current)
        break unless next_url

        current = next_url
        redirects += 1
        next
      end
      return response
    end
  rescue FetchError
    raise
  rescue StandardError => e
    raise FetchError.new("Webmention send failed: #{e.class}: #{e.message}", retryable: true)
  end

  def deliver(source, target, now: Time.now.utc)
    timestamp = now.utc.iso8601

    begin
      endpoint = discover_endpoint(target)
    rescue FetchError => e
      return failure_record(e, timestamp, terminal_status: "no_endpoint")
    end
    return { "status" => "no_endpoint", "attempted_at" => timestamp } unless endpoint

    begin
      response = send_webmention(endpoint, source, target)
    rescue FetchError => e
      return failure_record(e, timestamp, terminal_status: "rejected", extra: { "endpoint" => endpoint })
    end

    code = response.code.to_i
    if response.is_a?(Net::HTTPSuccess)
      {
        "status" => "sent",
        "endpoint" => endpoint,
        "sent_at" => timestamp,
      }
    else
      retryable = [408, 429].include?(code) || code >= 500 || (300...400).cover?(code)
      record = {
        "status" => retryable ? "failed" : "rejected",
        "endpoint" => endpoint,
        "attempted_at" => timestamp,
        "http_status" => code,
      }
      message = response.message.to_s.strip
      record["error"] = truncate(message) unless message.empty?
      record
    end
  end

  def already_processed?(record, now: Time.now.utc)
    return false unless record.is_a?(Hash)

    status = record["status"].to_s
    return true if TERMINAL_STATUSES.include?(status)
    return false unless status == "failed"

    attempted = parse_time(record["attempted_at"])
    return false unless attempted

    (now - attempted) < RETRY_INTERVAL
  end

  def load_state(path)
    return {} unless path && File.file?(path)

    raw = YAML.safe_load(File.read(path, encoding: "UTF-8"), aliases: false)
    return {} if raw.nil?
    raise "Expected a mapping in #{path}" unless raw.is_a?(Hash)

    raw.each_with_object({}) do |(source, records), state|
      next unless records.is_a?(Hash)

      state[source.to_s] = records.each_with_object({}) do |(target, record), entries|
        entries[target.to_s] = record.is_a?(Hash) ? record.transform_keys(&:to_s) : {}
      end
    end
  end

  def write_state(path, state)
    ordered = state.keys.sort.to_h do |source|
      records = state[source].is_a?(Hash) ? state[source] : {}
      sorted_records = records.keys.sort.to_h do |target|
        record = records[target].is_a?(Hash) ? records[target] : {}
        [target, record.keys.sort.to_h { |key| [key, record[key]] }]
      end
      [source, sorted_records]
    end

    FileUtils.mkdir_p(File.dirname(path))
    temp_path = "#{path}.tmp"
    File.write(temp_path, STATE_HEADER + YAML.dump(ordered))
    File.rename(temp_path, path)
  end

  def failure_record(error, timestamp, terminal_status:, extra: {})
    record = extra.merge("attempted_at" => timestamp, "error" => truncate(error.message))
    record["status"] = error.retryable ? "failed" : terminal_status
    record
  end

  def get_with_redirects(url)
    current = http_url(url)
    raise FetchError.new("Invalid target URL: #{url.inspect}", retryable: false) unless current

    redirects = 0
    loop do
      response = request_get(URI.parse(current))
      if response.is_a?(Net::HTTPRedirection)
        location = response["location"]
        if location && redirects < MAX_REDIRECTS
          next_url = resolve_http_url(location, current)
          raise FetchError.new("Invalid redirect location from #{current}", retryable: false) unless next_url

          current = next_url
          redirects += 1
          next
        end
        raise FetchError.new("Too many redirects or missing Location for #{url}", retryable: false)
      end

      unless response.is_a?(Net::HTTPSuccess)
        code = response.code.to_i
        retryable = code >= 500 || [408, 429].include?(code)
        raise FetchError.new("Target returned HTTP #{response.code}", retryable: retryable)
      end

      return [current, response]
    end
  rescue FetchError
    raise
  rescue StandardError => e
    raise FetchError.new("Target fetch failed: #{e.class}: #{e.message}", retryable: true)
  end

  def request_get(uri)
    http = build_http(uri)
    request = Net::HTTP::Get.new(request_path(uri))
    request["User-Agent"] = USER_AGENT
    request["Accept"] = "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"
    http.request(request)
  end

  def post_form(uri, source, target)
    http = build_http(uri)
    request = Net::HTTP::Post.new(request_path(uri))
    request["User-Agent"] = USER_AGENT
    request["Content-Type"] = "application/x-www-form-urlencoded"
    request["Accept"] = "application/json, text/plain, */*"
    request.body = URI.encode_www_form("source" => source, "target" => target)
    http.request(request)
  end

  def build_http(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme.to_s.downcase == "https"
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = READ_TIMEOUT
    http
  end

  def request_path(uri)
    path = uri.request_uri
    path.nil? || path.empty? ? "/" : path
  end

  def link_header_endpoints(header, base_url)
    split_link_header(header).filter_map do |entry|
      match = entry.match(/\A<([^>]*)>(.*)\z/m)
      next unless match

      href = match[1].strip
      rel_values = []
      match[2].to_s.scan(/;\s*([A-Za-z0-9!#$%&'*+\-.^_`|~]+)\s*=\s*(?:"((?:\\.|[^"])*)"|([^;]*))/m) do |name, quoted, bare|
        next unless name.downcase == "rel"

        value = quoted ? quoted.gsub(/\\(.)/, '\1') : bare
        rel_values.concat(rel_tokens(value))
      end
      next unless rel_values.include?("webmention")

      resolve_http_url(href, base_url)
    end.compact
  end

  def split_link_header(header)
    entries = []
    current = +""
    in_angles = false
    in_quotes = false
    escaped = false

    header.to_s.each_char do |char|
      if escaped
        current << char
        escaped = false
      elsif in_quotes
        current << char
        if char == "\\"
          escaped = true
        elsif char == '"'
          in_quotes = false
        end
      elsif in_angles
        current << char
        in_angles = false if char == ">"
      else
        case char
        when "<"
          in_angles = true
          current << char
        when '"'
          in_quotes = true
          current << char
        when ","
          entries << current.strip unless current.strip.empty?
          current = +""
        else
          current << char
        end
      end
    end
    entries << current.strip unless current.strip.empty?
    entries
  end

  def html_endpoint(body, base_url)
    html = body.to_s.gsub(/<!--.*?-->/m, "")
    base = base_url

    html.scan(/<base\b[^>]*>/i).each do |tag|
      resolved = resolve_http_url(parse_attributes(tag)["href"], base_url)
      next unless resolved

      base = resolved
      break
    end

    html.scan(/<(?:link|a)\b[^>]*>/i).each do |tag|
      attrs = parse_attributes(tag)
      next unless rel_tokens(attrs["rel"]).include?("webmention")

      endpoint = resolve_http_url(attrs["href"], base)
      return endpoint if endpoint
    end

    nil
  end

  def parse_attributes(tag)
    attrs = {}
    tag.to_s.scan(/([A-Za-z_:][-A-Za-z0-9_:.]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+))/) do |name, double_quoted, single_quoted, bare|
      value = double_quoted || single_quoted || bare || ""
      attrs[name.downcase] ||= CGI.unescapeHTML(value)
    end
    attrs
  end

  def rel_tokens(value)
    value.to_s.downcase.split(/\s+/).reject(&:empty?)
  end

  def http_url(value)
    url = value.to_s.strip
    return nil if url.empty?

    uri = URI.parse(url)
    return nil unless %w[http https].include?(uri.scheme&.downcase) && uri.host

    uri.fragment = nil
    uri.to_s
  rescue URI::Error, ArgumentError
    nil
  end

  def resolve_http_url(href, base_url)
    return nil if href.to_s.strip.empty? || base_url.to_s.strip.empty?

    uri = URI.join(base_url, href.to_s.strip)
    return nil unless %w[http https].include?(uri.scheme&.downcase) && uri.host

    uri.fragment = nil
    uri.to_s
  rescue URI::Error, ArgumentError
    nil
  end

  def parse_time(value)
    Time.iso8601(value.to_s)
  rescue ArgumentError
    nil
  end

  def truncate(message)
    text = message.to_s.gsub(/\s+/, " ").strip
    text.length > 300 ? "#{text[0, 300]}..." : text
  end
end
