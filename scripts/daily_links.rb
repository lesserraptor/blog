#!/usr/bin/env ruby
require "date"
require "fileutils"
require "optparse"
require "time"
require_relative "lib/bookmarks_repo"
require_relative "lib/front_matter"

options = {
  date: (Time.now.utc.to_date - 1).iso8601,
  posts_dir: "_posts",
  source: nil,
  repo: BookmarksRepo::DEFAULT_REPO,
}

OptionParser.new do |opts|
  opts.banner = "Usage: ruby scripts/daily_links.rb [options]"
  opts.on("--date YYYY-MM-DD", "Date to aggregate (default: yesterday UTC)") { |v| options[:date] = v }
  opts.on("--posts-dir DIR", "Posts directory (default: _posts)") { |v| options[:posts_dir] = v }
  opts.on("--source DIR", "Local bookmarks repo checkout") { |v| options[:source] = v }
  opts.on("--repo URL", "Bookmarks git repo") { |v| options[:repo] = v }
end.parse!

def tag_slug(tag)
  tag.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-+|-+\z/, "")
end

def escape_link_text(text)
  text.to_s
      .gsub("\\", "\\\\")
      .gsub("[", "\\[")
      .gsub("]", "\\]")
      .gsub("|", "\\|")
end

def escape_table_pipe(text)
  text.to_s.gsub("|", "\\|")
end

target_date = Date.iso8601(options[:date])

BookmarksRepo.with_records(source: options[:source], repo: options[:repo]) do |records|
  day_records = records.select do |record|
    Time.iso8601(record.fetch("created_at")).utc.to_date == target_date
  end.sort_by { |record| record.fetch("created_at") }

  if day_records.empty?
    puts "No bookmarks found for #{target_date}"
    exit 0
  end

  FileUtils.mkdir_p(options[:posts_dir])
  filename = File.join(options[:posts_dir], "#{target_date.iso8601}-links.md")

  lines = day_records.map do |record|
    title = escape_link_text(record.fetch("title"))
    url = record.fetch("url").to_s.gsub("|", "%7C")
    line = "- [#{title}](<#{url}>)"

    note = escape_table_pipe(record["note"].to_s.strip)
    line += "\n  - #{note.gsub(/\n+/, "\n    ")}" unless note.empty?

    tags = Array(record["tags"]).map(&:to_s)
    unless tags.empty?
      tag_links = tags.map do |tag|
        label = escape_link_text(tag)
        "[#{label}](/bookmarks/tags/#{tag_slug(tag)}/)"
      end
      line += "\n  - tags: #{tag_links.join(', ')}"
    end

    line
  end

  front_matter = {
    "layout" => "post",
    "title" => "links for #{target_date.iso8601}",
    "date" => target_date.iso8601,
    "tags" => ["links"],
  }

  File.write(filename, FrontMatter.render(front_matter, lines.join("\n") + "\n"))
  puts "Wrote #{filename} with #{day_records.length} bookmarks"
end
