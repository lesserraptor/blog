#!/usr/bin/env ruby
require "date"
require "fileutils"
require "optparse"
require "time"
require_relative "lib/bookmarks_repo"
require_relative "lib/front_matter"

options = {
  date: nil,
  posts_dir: "_posts",
  source: nil,
  repo: BookmarksRepo::DEFAULT_REPO,
  force: false,
}

OptionParser.new do |opts|
  opts.banner = "Usage: ruby scripts/daily_links.rb [options]"
  opts.on("--date YYYY-MM-DD", "Date to aggregate (default: catch up through yesterday UTC)") { |v| options[:date] = v }
  opts.on("--posts-dir DIR", "Posts directory (default: _posts)") { |v| options[:posts_dir] = v }
  opts.on("--source DIR", "Local bookmarks repo checkout") { |v| options[:source] = v }
  opts.on("--repo URL", "Bookmarks git repo") { |v| options[:repo] = v }
  opts.on("--force", "Overwrite existing daily links posts") { options[:force] = true }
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

def existing_post_dates(posts_dir)
  Dir.glob(File.join(posts_dir, "*-links.md")).filter_map do |path|
    match = /\A(\d{4}-\d{2}-\d{2})-links\.md\z/.match(File.basename(path))
    next unless match

    begin
      Date.iso8601(match[1])
    rescue Date::Error
      nil
    end
  end
end

now = Time.now.utc
yesterday = now.to_date - 1
target_dates =
  if options[:date]
    [Date.iso8601(options[:date])]
  else
    latest = existing_post_dates(options[:posts_dir]).max
    start_date = latest ? latest + 1 : yesterday
    (start_date..yesterday).to_a
  end

if target_dates.empty?
  puts "Daily links posts are up to date through #{yesterday}"
  exit 0
end

BookmarksRepo.with_records(source: options[:source], repo: options[:repo]) do |records|
  records_by_date = records.group_by do |record|
    Time.iso8601(record.fetch("created_at")).utc.to_date
  end

  FileUtils.mkdir_p(options[:posts_dir])

  target_dates.each_with_index do |target_date, index|
    filename = File.join(options[:posts_dir], "#{target_date.iso8601}-links.md")
    if File.exist?(filename) && !options[:force]
      puts "Skipping #{filename} (already exists)"
      next
    end

    day_records = (records_by_date[target_date] || []).sort_by { |record| record.fetch("created_at") }
    if day_records.empty?
      puts "No bookmarks found for #{target_date}"
      next
    end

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

    # Timestamp the post when it is generated so the site orders it by posting
    # time. Keep the URL tied to the date being summarized. Backfilled posts
    # get timestamps one second apart, preserving the order of their dates.
    post_time = now - (target_dates.length - 1 - index)
    front_matter = {
      "layout" => "post",
      "title" => "links for #{target_date.iso8601}",
      "date" => post_time.iso8601,
      "permalink" => "/#{target_date.strftime("%Y/%m/%d")}/links.html",
      "tags" => ["links"],
    }

    File.write(filename, FrontMatter.render(front_matter, lines.join("\n") + "\n"))
    puts "Wrote #{filename} with #{day_records.length} bookmarks"
  end
end
