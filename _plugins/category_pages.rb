require "time"
require_relative "pagination"

module CategoryPages
  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      configs = site.data["category_pages"]
      return unless configs.is_a?(Array)

      entries = collect_entries(site)
      pinned_entries = entries.select { |entry| entry["kind"] == "pinned_link" }
      post_entries = entries.select { |entry| entry["kind"] == "post" }

      configs.each do |config|
        slug = config["slug"].to_s
        next if slug.empty?

        pinned_tags = Array(config["pinned_tags"]).map(&:to_s)
        pinned_items = pinned_entries.select { |entry| tags_match?(entry["tags"], pinned_tags) }
        sort_by = (config["sort_by"] || "date").to_s
        sort_order = (config["sort_order"] || (sort_by == "date" ? "desc" : "asc")).to_s
        pinned_items = sort_entries(pinned_items, sort_by, sort_order)

        post_tags = Array(config["post_tags"]).map(&:to_s)
        post_items = post_entries.select do |entry|
          next false unless tags_match?(entry["tags"], post_tags)
          next false if post_tags.include?("music") && entry["type"] == "bookmarks" && entry["music_video"]

          true
        end
        post_sort_by = (config["post_sort_by"] || "date").to_s
        post_sort_order = (config["post_sort_order"] || (post_sort_by == "date" ? "desc" : "asc")).to_s
        post_items = sort_entries(post_items, post_sort_by, post_sort_order)

        tag_nav = config["tag_nav"] ? build_tag_nav(post_items, config, slug) : []
        music_export_entries = slug == "music" ? build_music_export_entries(post_entries) : []
        per_page = site.config["paginate"] || 5
        base_url = config["permalink"] || "/#{slug}/"

        pages = CategoryPagination.paginate(post_items, per_page)
        pages.each_with_index do |page_items, index|
          page_number = index + 1
          pager = CategoryPagination.pager(page_number, pages.length, base_url)
          page_url = CategoryPagination.page_url(base_url, page_number)
          site.pages << CategoryPage.new(
            site, config, pinned_tags, pinned_items, post_tags, page_items,
            tag_nav: tag_nav,
            title: page_number == 1 ? :default : nil,
            permalink: page_url,
            pager: pager,
            rss_url: config["rss_url"],
            music_export_entries: music_export_entries
          )
        end

        tag_nav.each do |tag_entry|
          tag = tag_entry["name"]
          tagged_items = post_items.select { |entry| entry["tags"].include?(tag) }
          tag_base_url = tag_entry["url"]
          tag_pages = CategoryPagination.paginate(tagged_items, per_page)

          tag_pages.each_with_index do |page_items, index|
            page_number = index + 1
            pager = CategoryPagination.pager(page_number, tag_pages.length, tag_base_url)
            page_url = CategoryPagination.page_url(tag_base_url, page_number)
            site.pages << CategoryPage.new(
              site, config, pinned_tags, pinned_items, [tag], page_items,
              tag_nav: tag_nav,
              title: nil,
              permalink: page_url,
              pager: pager,
              rss_url: config["rss_url"]
            )
          end
        end
      end
    end

    private

    def collect_entries(site)
      entries = []
      site.collections.each do |label, collection|
        next if label == "tags"

        collection.docs.each do |doc|
          entries << build_entry(site, doc, label)
        end
      end
      entries
    end

    def render_liquid(site, doc, content)
      return content if content.nil? || content.empty?
      return content unless content.include?("{%") || content.include?("{{")

      payload = site.site_payload
      payload["page"] = doc.to_liquid
      info = {
        registers: { site: site, page: payload["page"] },
        strict_filters: site.config.dig("liquid", "strict_filters"),
        strict_variables: site.config.dig("liquid", "strict_variables"),
      }
      Jekyll::Renderer.new(site, doc, payload).render_liquid(content, payload, info, doc.path)
    end

    def build_entry(site, doc, label)
      data = doc.data
      title = data["title"].to_s
      if title.empty? && data["artist"]
        title = "#{data['artist']} - #{data['song']}"
      end

      summary = if label == "posts"
                  doc.content.to_s.gsub(%r!<[^>]+>!, " ").gsub(/\s+/, " ").strip
                elsif label == "links"
                  description = data["description"].to_s.strip
                  description = doc.content.to_s.strip if description.empty?
                  render_liquid(site, doc, description)
                else
                  data["note"].to_s
                end

      {
        "title" => title,
        "url" => doc.url,
        "link" => data["link"].to_s,
        "embed" => data["embed"].to_s,
        "date" => coerce_date(data["date"]),
        "tags" => normalize_tags(data["tags"]),
        "summary" => summary,
        "kind" => label == "links" ? "pinned_link" : "post",
        "type" => label,
        "artist" => data["artist"].to_s,
        "song" => data["song"].to_s,
        "music_video" => data["music_video"] == true,
      }
    end

    def build_music_export_entries(entries)
      entries.select { |entry| %w[music music_bookmarks].include?(entry["type"]) }
        .sort_by { |entry| [entry["date"] ? entry["date"].to_f : 0.0, entry["title"].to_s.downcase] }
        .map do |entry|
          artist = entry["artist"].to_s.strip
          title = entry["song"].to_s.strip
          title = entry["title"].to_s.strip if title.empty?
          title = title.sub(/\A#{Regexp.escape(artist)} - /, "") unless artist.empty?
          {
            "title" => title,
            "artist" => artist,
            "date" => entry["date"] ? entry["date"].strftime("%Y-%m-%d") : "",
          }
        end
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

    def tags_match?(item_tags, required_tags)
      return false if required_tags.empty?

      (required_tags - item_tags).empty?
    end

    def build_tag_nav(items, config, slug)
      excluded = Array(config["tag_nav_exclude"]).map(&:to_s)
      counts = Hash.new(0)
      items.each do |entry|
        entry["tags"].each do |tag|
          next if excluded.include?(tag)

          counts[tag] += 1
        end
      end

      counts.sort_by { |name, count| [-count, name] }.map do |name, count|
        tag_slug = Jekyll::Utils.slugify(name)
        {
          "name" => name,
          "count" => count,
          "slug" => tag_slug,
          "url" => "/#{slug}/tags/#{tag_slug}/",
        }
      end
    end

    def sort_entries(entries, sort_by, sort_order)
      key = sort_by.to_s
      order = sort_order.to_s.downcase

      sorted = entries.sort_by do |entry|
        value = entry[key]
        if key == "date"
          value.is_a?(Time) ? value.to_f : 0.0
        else
          value.to_s.downcase
        end
      end

      order == "desc" ? sorted.reverse : sorted
    end
  end

  class CategoryPage < Jekyll::PageWithoutAFile
    def initialize(site, config, pinned_tags, pinned_items, post_tags, post_items, tag_nav: [], title: :default, permalink: nil, pager: nil, rss_url: nil, music_export_entries: [])
      slug = config["slug"].to_s
      page_name = if permalink
                    permalink.sub(%r{\A/}, "").gsub(%r{/}, "-").gsub(%r{-+\z}, "") + ".html"
                  else
                    "#{slug}.html"
                  end
      super(site, site.source, "", page_name)
      page_data = {
        "layout" => config["layout"] || "category",
        "slug" => slug,
        "pinned_tags" => pinned_tags,
        "post_tags" => post_tags,
        "pinned_items" => pinned_items,
        "post_items" => post_items,
        "tag_nav" => tag_nav,
        "pagination" => pager,
        "rss_url" => rss_url,
        "music_export_entries" => music_export_entries,
        "permalink" => permalink || config["permalink"] || "/#{slug}/",
      }
      if title == :default
        page_data["title"] = config["title"] || slug
      elsif !title.nil?
        page_data["title"] = title
      end
      self.data = page_data
      self.content = ""
    end
  end
end
