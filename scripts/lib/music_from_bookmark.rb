require "date"
require "uri"
require "yaml"

module MusicFromBookmark
  EMBED_TEMPLATE = '<iframe width="560" height="315" src="https://www.youtube.com/embed/%s" title="YouTube video player" frameborder="0" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" referrerpolicy="strict-origin-when-cross-origin" allowfullscreen></iframe>'.freeze
  YOUTUBE_HOSTS = %w[youtube.com youtube-nocookie.com].freeze
  VIDEO_ID_PATTERN = /\A[A-Za-z0-9_-]{11}\z/
  VIDEO_TITLE_SUFFIX = /\A(?:official\s+|hd\s+|4k\s+|music\s+)*(?:video|audio|lyric\s+video|visualizer|performance\s+video|live\s+video|mv)\z/i
  OVERRIDE_FIELDS = %w[title artist song note link embed].freeze

  module_function

  def youtube_id(url)
    uri = URI.parse(url.to_s)
    host = uri.host.to_s.downcase.sub(/\A(?:www\.|m\.|music\.)/, "")
    id = if host == "youtu.be"
           uri.path.to_s.sub(%r{\A/}, "").split("/").first
         elsif YOUTUBE_HOSTS.include?(host)
           case uri.path.to_s
           when "/watch"
             URI.decode_www_form(uri.query.to_s).to_h["v"]
           when %r{\A/(?:shorts|live|embed)/([^/?#]+)}
             Regexp.last_match(1)
           end
         end
    id = id.to_s
    id.match?(VIDEO_ID_PATTERN) ? id : nil
  rescue URI::InvalidURIError, ArgumentError
    nil
  end

  def embed(video_id)
    format(EMBED_TEMPLATE, video_id)
  end

  def clean_title(title)
    cleaned = title.to_s.strip.sub(/\s*-\s*YouTube\s*\z/i, "")
    loop do
      before = cleaned
      cleaned = cleaned.sub(/\s*(?:\(([^()]*)\)|\[([^\[\]]*)\])\s*\z/) do |full|
        inner = (Regexp.last_match(1) || Regexp.last_match(2)).to_s.strip
        inner.match?(VIDEO_TITLE_SUFFIX) ? "" : full
      end.strip
      break if cleaned == before
    end
    cleaned.empty? ? title.to_s.strip : cleaned
  end

  def split_title(title)
    parts = title.to_s.split(/\s+-\s+/, 2)
    return [nil, nil] unless parts.length == 2

    artist = parts[0].strip
    song = parts[1].strip
    artist.empty? || song.empty? ? [nil, nil] : [artist, song]
  end

  def slugify(text)
    ascii = text.to_s.unicode_normalize(:nfkd).encode("ASCII", invalid: :replace, undef: :replace, replace: "")
    ascii.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-+|-+\z/, "")[0, 80].to_s.sub(/-+\z/, "")
  end

  def music_bookmark?(record)
    tags = Array(record["tags"]).map { |tag| tag.to_s.downcase }
    tags.include?("music") && !youtube_id(record["url"]).nil?
  end

  def derive(record, override = {})
    return nil unless music_bookmark?(record)

    override ||= {}
    return nil if override["hidden"] == true

    video_id = youtube_id(record["url"])
    raw_title = record["title"].to_s.strip
    title = clean_title(raw_title)
    artist, song = split_title(title)

    data = {
      "layout" => "music",
      "title" => title.empty? ? raw_title : title,
      "date" => record["created_at"],
      "tags" => ["music"],
      "link" => "https://www.youtube.com/watch?v=#{video_id}",
      "embed" => embed(video_id),
      "note" => record["note"].to_s,
      "bookmark_id" => record["id"],
    }
    data["artist"] = artist if artist
    data["song"] = song if song

    OVERRIDE_FIELDS.each do |field|
      next unless override.key?(field)

      value = override[field]
      data[field] = value.nil? ? "" : value.to_s
    end

    data
  end

  def load_overrides(path)
    return {} unless path && File.file?(path)

    raw = YAML.safe_load(File.read(path, encoding: "UTF-8"), permitted_classes: [Date, Time], aliases: false)
    case raw
    when Array
      raw.each_with_object({}) do |entry, overrides|
        next unless entry.is_a?(Hash)

        video_id = entry["video_id"].to_s
        overrides[video_id] = entry unless video_id.empty?
      end
    when Hash
      raw.each_with_object({}) do |(video_id, entry), overrides|
        overrides[video_id.to_s] = entry.is_a?(Hash) ? entry : {}
      end
    else
      {}
    end
  end

  def load_manual_music(dir)
    return [] unless dir && Dir.exist?(dir)

    Dir.glob(File.join(dir, "*.md")).sort.map do |path|
      data = parse_front_matter(File.read(path, encoding: "UTF-8"))
      {
        "slug" => File.basename(path, ".md"),
        "video_id" => youtube_id(data["link"]),
      }
    end
  end

  def parse_front_matter(content)
    return {} unless content =~ /\A---\s*\r?\n(.*?)\r?\n---\s*(?:\r?\n|\z)/m

    YAML.safe_load(Regexp.last_match(1), permitted_classes: [Date, Time], aliases: false) || {}
  rescue Psych::SyntaxError
    {}
  end
end
