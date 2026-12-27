#!/usr/bin/env ruby
require "fileutils"
require "optparse"
require_relative "lib/bookmarks_repo"
require_relative "lib/front_matter"
require_relative "lib/music_from_bookmark"

options = {
  out: "_bookmarks",
  music_out: "_music_bookmarks",
  music_dir: "_music",
  overrides: "_data/music_overrides.yml",
  source: nil,
  repo: BookmarksRepo::DEFAULT_REPO,
}

OptionParser.new do |opts|
  opts.banner = "Usage: ruby scripts/sync_bookmarks.rb [options]"
  opts.on("--out DIR", "Bookmark output directory (default: _bookmarks)") { |v| options[:out] = v }
  opts.on("--music-out DIR", "Generated music output directory (default: _music_bookmarks)") { |v| options[:music_out] = v }
  opts.on("--music-dir DIR", "Hand-written music directory (default: _music)") { |v| options[:music_dir] = v }
  opts.on("--overrides PATH", "Music overrides YAML (default: _data/music_overrides.yml)") { |v| options[:overrides] = v }
  opts.on("--source DIR", "Local bookmarks repo checkout") { |v| options[:source] = v }
  opts.on("--repo URL", "Bookmarks git repo") { |v| options[:repo] = v }
end.parse!

BookmarksRepo.with_records(source: options[:source], repo: options[:repo]) do |records|
  overrides = MusicFromBookmark.load_overrides(options[:overrides])
  manual_music = MusicFromBookmark.load_manual_music(options[:music_dir])
  manual_video_ids = manual_music.map { |entry| entry["video_id"] }.compact
  used_slugs = manual_music.map { |entry| entry["slug"] }.to_h { |slug| [slug, true] }

  out = options[:out]
  FileUtils.mkdir_p(out)
  Dir.glob(File.join(out, "*.md")).each { |path| File.delete(path) }

  generated_music = []
  seen_video_ids = {}

  records.sort_by { |record| [record["created_at"].to_s, record["id"].to_s] }.each do |record|
    id = record.fetch("id")
    tags = Array(record["tags"]).map(&:to_s) + ["bookmark"]
    tags.uniq!

    raw_tags = Array(record["tags"]).map(&:to_s)
    video_id = MusicFromBookmark.youtube_id(record["url"])
    music_video = raw_tags.any? { |tag| tag.downcase == "music" } && !video_id.nil?

    front_matter = {
      "layout" => "bookmark",
      "title" => record.fetch("title"),
      "link" => record.fetch("url"),
      "note" => record["note"].to_s,
      "bookmark_id" => id,
      "date" => record.fetch("created_at"),
      "created_at" => record.fetch("created_at"),
      "updated_at" => record.fetch("updated_at"),
      "tags" => tags,
    }
    front_matter["music_video"] = true if music_video

    File.write(File.join(out, "#{id}.md"), FrontMatter.render(front_matter))

    next unless music_video
    next if manual_video_ids.include?(video_id)
    next if seen_video_ids[video_id]

    override = overrides[video_id] || {}
    music_data = MusicFromBookmark.derive(record, override)
    next if music_data.nil?

    seen_video_ids[video_id] = true
    base_slug = MusicFromBookmark.slugify([music_data["artist"], music_data["song"]].compact.join(" "))
    base_slug = video_id.downcase if base_slug.empty?
    slug = base_slug
    slug = "#{base_slug}-#{video_id.downcase}" if used_slugs.key?(slug)
    suffix = 2
    while used_slugs.key?(slug)
      slug = "#{base_slug}-#{video_id.downcase}-#{suffix}"
      suffix += 1
    end
    used_slugs[slug] = true
    generated_music << [slug, music_data]
  end

  music_out = options[:music_out]
  FileUtils.mkdir_p(music_out)
  Dir.glob(File.join(music_out, "*.md")).each { |path| File.delete(path) }
  generated_music.each do |slug, music_data|
    File.write(File.join(music_out, "#{slug}.md"), FrontMatter.render(music_data))
  end

  puts "Synced #{records.length} bookmarks into #{out}"
  puts "Generated #{generated_music.length} music entries into #{music_out}"
end
