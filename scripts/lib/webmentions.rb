require "json"
require "net/http"
require "time"
require "uri"

module Webmentions
  API_URL = "https://webmention.io/api/mentions.jf2".freeze
  USER_AGENT = "lesserraptor-blog-webmentions/1.0".freeze
  TARGET_BATCH_SIZE = 25
  PER_PAGE = 1000
  MAX_CONTENT_LENGTH = 2000
  ENTRY_COLLECTIONS = %w[links music music_bookmarks bookmarks].freeze

  module_function

  def load_site(source = Dir.pwd)
    require "jekyll"

    config = Jekyll.configuration("source" => source, "quiet" => true)
    site = Jekyll::Site.new(config)
    site.read
    site
  end

  def site_base(site)
    base = site.config["url"].to_s.sub(%r{/+\z}, "")
    baseurl = site.config["baseurl"].to_s.sub(%r{\A/}, "").sub(%r{/+\z}, "")
    base = "#{base}/#{baseurl}" unless baseurl.empty?
    raise "Set site url in _config.yml before building page URLs" if base.empty?

    base
  end

  def post_urls(site)
    base = site_base(site)
    site.posts.docs.map { |doc| "#{base}#{doc.url}" }.uniq.sort
  end

  def entry_urls(site)
    base = site_base(site)
    docs = site.posts.docs + ENTRY_COLLECTIONS.flat_map do |label|
      collection = site.collections[label]
      collection ? collection.docs : []
    end
    docs.map { |doc| "#{base}#{doc.url}" }.uniq.sort
  end

  def fetch_all(targets, api_url: API_URL, batch_size: TARGET_BATCH_SIZE, per_page: PER_PAGE)
    allowed_targets = targets.to_h { |target| [target, true] }
    mentions = {}

    targets.each_slice(batch_size) do |batch|
      page = 0
      total_pages = 1

      loop do
        feed = get_json(api_url, batch, page, per_page)
        entries = feed["children"]
        raise "Unexpected response from Webmention API" unless entries.is_a?(Array)

        entries.each do |raw|
          entry = normalize(raw, allowed_targets)
          next unless entry

          key = [entry["target"], entry["id"] || [entry["source"], entry["property"], entry["author_name"]]]
          mentions[key] = entry
        end

        paging = feed["paging"]
        total_pages = paging["total-pages"].to_i if page.zero? && paging.is_a?(Hash)
        page += 1
        break if page >= total_pages || entries.empty?
      end
    end

    mentions.values
  end

  def normalize(raw, allowed_targets)
    return nil unless raw.is_a?(Hash)
    return nil if raw["wm-private"] == true
    return nil if raw["wm-property"].to_s.strip == "rsvp"

    target = raw["wm-target"].to_s.strip
    return nil unless allowed_targets.key?(target)

    author = raw["author"]
    author = author.first if author.is_a?(Array)
    author = {} unless author.is_a?(Hash)

    author_name = author["name"].to_s.strip
    author_name = "Someone" if author_name.empty?

    source = http_url(raw["wm-source"]) || http_url(raw["url"])

    {
      "id" => raw["wm-id"],
      "property" => normalize_property(raw["wm-property"]),
      "target" => target,
      "source" => source.to_s,
      "author_name" => author_name,
      "author_url" => http_url(author["url"]).to_s,
      "author_photo" => http_url(author["photo"]).to_s,
      "published" => (raw["published"] || raw["wm-received"]).to_s.strip,
      "content" => plain_text(raw),
    }
  end

  def normalize_property(value)
    property = value.to_s.strip
    %w[in-reply-to mention-of like-of repost-of bookmark-of].include?(property) ? property : "mention-of"
  end

  def plain_text(raw)
    content = raw["content"]
    text = if content.is_a?(Hash)
             content["text"].to_s
           elsif content.is_a?(String)
             content
           else
             ""
           end
    text = raw["name"].to_s if text.strip.empty?
    text = text.gsub(/\r\n?/, "\n").strip
    return text if text.length <= MAX_CONTENT_LENGTH

    "#{text[0, MAX_CONTENT_LENGTH].rstrip}..."
  end

  def http_url(value)
    url = value.to_s.strip
    return nil if url.empty?

    uri = URI.parse(url)
    return nil unless %w[http https].include?(uri.scheme&.downcase) && uri.host

    url
  rescue URI::InvalidURIError
    nil
  end

  def group_by_target(entries)
    entries
      .group_by { |entry| entry["target"] }
      .sort_by { |target, _| target }
      .to_h do |target, list|
        [target, list.sort_by { |entry| [published_timestamp(entry["published"]), entry["id"].to_i] }]
      end
  end

  def published_timestamp(value)
    Time.parse(value.to_s).to_f
  rescue ArgumentError
    0.0
  end

  def get_json(api_url, targets, page, per_page)
    uri = URI.parse(api_url)
    raise ArgumentError, "Webmention API URL must be http(s)" unless %w[http https].include?(uri.scheme&.downcase) && uri.host

    query = targets.map { |target| ["target[]", target] }
    query += [["page", page.to_s], ["per-page", per_page.to_s]]
    encoded = URI.encode_www_form(query)
    uri.query = [uri.query, encoded].compact.reject(&:empty?).join("&")

    request = Net::HTTP::Get.new(uri.request_uri)
    request["Accept"] = "application/json"
    request["User-Agent"] = USER_AGENT

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 10
    http.read_timeout = 20
    response = http.request(request)
    raise "Webmention API returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  end
end
