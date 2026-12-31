require "open3"
require "time"

# Posts whose date comes only from the filename (or a date-only `date:` field)
# otherwise sort at midnight, which puts them below generated links posts
# timestamped later the same day. Use the time of day from the post's first git
# commit so posts sort in the order they were actually posted, while keeping
# the filename date (important for archived/backdated posts). Posts with an
# explicit time in front matter are left alone.
module PostDateFallback
  DATE_ONLY = /\A\d{4}-\d{2}-\d{2}\z/.freeze

  module_function

  def date_only?(doc)
    content = File.read(doc.path, encoding: "UTF-8")
    return true unless content.start_with?("---")

    front_matter = content.split(/^---\s*$/, 3)[1]
    return true unless front_matter

    line = front_matter.lines.find { |l| l.match?(/\Adate:\s*/) }
    return true unless line

    value = line.sub(/\Adate:\s*/, "").strip
    if value.length >= 2 && %w[" '].include?(value[0]) && value[-1] == value[0]
      value = value[1..-2]
    end
    DATE_ONLY.match?(value)
  end

  def first_commit_time(source, relative_path)
    out, status = Open3.capture2(
      "git", "-C", source, "log", "--follow", "--reverse", "--format=%cI", "--", relative_path
    )
    return nil unless status.success?

    value = out.lines.first&.strip
    return nil if value.nil? || value.empty?

    Time.parse(value)
  rescue StandardError
    nil
  end

  def apply(site)
    site.posts.docs.each do |doc|
      next unless date_only?(doc)

      match = /\A(\d{4}-\d{2}-\d{2})-/.match(File.basename(doc.path))
      next unless match

      filename_date = match[1]
      posted_at = first_commit_time(site.source, doc.relative_path) || File.mtime(doc.path)
      posted_at = posted_at.getlocal

      # Leave intentionally backdated posts at their filename date.
      next unless posted_at.strftime("%Y-%m-%d") == filename_date

      doc.data["date"] = posted_at
    end

    site.posts.docs.sort!
  end
end

Jekyll::Hooks.register :site, :post_read do |site|
  PostDateFallback.apply(site)
end
