require "time"
require_relative "pagination"

module TaggedEntries
  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      entries_by_tag = Hash.new { |hash, key| hash[key] = [] }
      post_tag_counts = Hash.new(0)
      taggable_docs(site).each do |doc|
        tags = normalize_tags(doc.data["tags"])
        tags.each do |tag|
          entries_by_tag[tag] << build_entry(doc)
          post_tag_counts[tag] += 1 if doc.collection && doc.collection.label == "posts"
        end
      end

      sorted_entries = entries_by_tag.transform_values do |entries|
        entries.sort_by { |entry| entry["date_sort"] }.reverse.map do |entry|
          entry.reject { |key, _| key == "date_sort" }
        end
      end
      site.data["tag_entries"] = sorted_entries
      site.data["tag_list"] = build_tag_list(post_tag_counts)
      generate_tag_pages(site, sorted_entries)
    end

    private

    def build_tag_list(post_tag_counts)
      post_tag_counts.map do |name, count|
        slug = Jekyll::Utils.slugify(name)
        {
          "name" => name,
          "count" => count,
          "slug" => slug,
          "url" => "/tags/#{slug}/",
        }
      end.sort_by { |tag| [-tag["count"], tag["name"]] }
    end

    def generate_tag_pages(site, entries_by_tag)
      per_page = site.config["paginate"] || 5
      entries_by_tag.each do |tag_name, entries|
        slug = Jekyll::Utils.slugify(tag_name)
        next if slug.nil? || slug.empty?

        base_url = "/tags/#{slug}/"
        pages = CategoryPagination.paginate(entries, per_page)
        pages.each_with_index do |page_entries, index|
          page_number = index + 1
          pager = CategoryPagination.pager(page_number, pages.length, base_url)
          permalink = CategoryPagination.page_url(base_url, page_number)
          site.pages << TagPage.new(site, tag_name, page_entries, pager, permalink)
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
      tokens = case raw
               when String
                 [raw]
               when Array
                 raw
               else
                 []
               end

      tokens.flat_map { |tag| tag.to_s.split(/[\s,]+/) }
        .map(&:strip)
        .reject(&:empty?)
        .uniq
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
