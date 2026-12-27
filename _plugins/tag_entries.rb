require "time"
require_relative "pagination"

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

      sorted_entries = entries_by_tag.transform_values do |entries|
        entries.sort_by { |entry| entry["date_sort"] }.reverse.map do |entry|
          entry.reject { |key, _| key == "date_sort" }
        end
      end
      site.data["tag_entries"] = sorted_entries
      paginate_tag_pages(site, sorted_entries)
    end

    private

    def paginate_tag_pages(site, entries_by_tag)
      tags_collection = site.collections["tags"]
      return unless tags_collection

      per_page = site.config["paginate"] || 5
      tags_collection.docs.each do |tag_doc|
        tag_name = tag_doc.data["tag-name"] || tag_doc.basename_without_ext
        entries = entries_by_tag[tag_name] || []
        base_url = tag_doc.url
        pages = CategoryPagination.paginate(entries, per_page)

        pages.each_with_index do |page_entries, index|
          page_number = index + 1
          pager = CategoryPagination.pager(page_number, pages.length, base_url)
          if page_number == 1
            tag_doc.data["tagged_entries"] = page_entries
            tag_doc.data["pagination"] = pager
          else
            permalink = CategoryPagination.page_url(base_url, page_number)
            site.pages << TagPage.new(site, tag_name, page_entries, pager, permalink)
          end
        end
      end
    end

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

  class TagPage < Jekyll::PageWithoutAFile
    def initialize(site, tag_name, entries, pager, permalink)
      page_name = permalink.sub(%r{\A/}, "").gsub(%r{/}, "-").gsub(%r{-+\z}, "") + ".html"
      super(site, site.source, "", page_name)
      self.data = {
        "layout" => "tags",
        "tag-name" => tag_name,
        "tagged_entries" => entries,
        "pagination" => pager,
        "permalink" => permalink,
      }
      self.content = ""
    end
  end
end
