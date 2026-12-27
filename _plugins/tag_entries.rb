require "time"

module TaggedEntries
  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      entries_by_tag = Hash.new { |hash, key| hash[key] = [] }
      taggable_docs(site).each do |doc|
        normalize_tags(doc.data["tags"]).each do |tag|
          next if tag.empty?

          entries_by_tag[tag] << build_entry(doc)
        end
      end

      site.data["tag_entries"] = entries_by_tag.transform_values do |entries|
        entries.sort_by { |entry| entry["date_sort"] }.reverse.map do |entry|
          entry.reject { |key, _| key == "date_sort" }
        end
      end
    end

    private

    def taggable_docs(site)
      docs = []
      docs.concat(site.posts.docs) if site.posts
      bookmarks = site.collections["bookmarks"]
      docs.concat(bookmarks.docs) if bookmarks
      docs
    end

    def build_entry(doc)
      data = doc.data
      date = coerce_date(data["date"])
      label = doc.collection ? doc.collection.label : ""
      summary = if label == "posts"
                  doc.content.to_s.gsub(%r!<[^>]+>!, " ").gsub(/\s+/, " ").strip
                else
                  data["note"].to_s
                end

      {
        "title" => data["title"].to_s,
        "url" => doc.url,
        "link" => data["link"].to_s,
        "date" => date,
        "date_sort" => date ? date.to_f : 0.0,
        "summary" => summary,
        "type" => label,
      }
    end

    def normalize_tags(raw)
      case raw
      when String
        raw.split(/\s+/).reject(&:empty?)
      when Array
        raw.map(&:to_s).reject(&:empty?)
      else
        []
      end
    end

    def coerce_date(value)
      return nil if value.nil?
      return value if value.is_a?(Time)
      return value.to_time if value.respond_to?(:to_time)

      Time.parse(value.to_s)
    rescue ArgumentError
      nil
    end
  end
end
