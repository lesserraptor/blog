#!/usr/bin/env ruby
require "fileutils"
require "optparse"
require_relative "lib/bookmarks_repo"
require_relative "lib/front_matter"

options = {
  out: "_bookmarks",
  source: nil,
  repo: BookmarksRepo::DEFAULT_REPO,
}

OptionParser.new do |opts|
  opts.banner = "Usage: ruby scripts/sync_bookmarks.rb [options]"
  opts.on("--out DIR", "Output directory (default: _bookmarks)") { |v| options[:out] = v }
  opts.on("--source DIR", "Local bookmarks repo checkout") { |v| options[:source] = v }
  opts.on("--repo URL", "Bookmarks git repo") { |v| options[:repo] = v }
end.parse!

BookmarksRepo.with_records(source: options[:source], repo: options[:repo]) do |records|
  out = options[:out]
  FileUtils.mkdir_p(out)
  Dir.glob(File.join(out, "*.md")).each { |path| File.delete(path) }

  records.each do |record|
    id = record.fetch("id")
    tags = Array(record["tags"]).map(&:to_s) + ["bookmark"]
    tags.uniq!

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

    File.write(File.join(out, "#{id}.md"), FrontMatter.render(front_matter))
  end

  puts "Synced #{records.length} bookmarks into #{out}"
end
