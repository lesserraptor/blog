module CategoryPagination
  module_function

  def paginate(items, per_page)
    per_page = [per_page.to_i, 1].max
    pages = items.each_slice(per_page).to_a
    pages.empty? ? [[]] : pages
  end

  def pager(page_number, total_pages, base_url)
    base = normalize_base(base_url)
    previous_path = if page_number <= 1
                      nil
                    elsif page_number == 2
                      base
                    else
                      "#{base}page#{page_number - 1}/"
                    end
    next_path = page_number < total_pages ? "#{base}page#{page_number + 1}/" : nil

    {
      "page" => page_number,
      "total_pages" => total_pages,
      "base_url" => base,
      "previous_page_path" => previous_path,
      "next_page_path" => next_path,
    }
  end

  def nav_pages(current, total)
    current = current.to_i
    total = total.to_i
    return [] if total <= 0 || current < 1

    visible = if total <= 8
                (1..total).to_a
              else
                pages = [1, total]
                pages.concat([(current - 1), current, (current + 1)])
                pages.concat([2, 3]) if current <= 3
                pages.concat([total - 2, total - 1]) if current >= total - 2
                pages.select { |page| page >= 1 && page <= total }.uniq.sort
              end

    output = []
    previous = nil
    visible.each do |page|
      output << "ellipsis" if previous && page - previous > 1
      output << page.to_s
      previous = page
    end
    output
  end

  def page_url(base_url, page_number)
    base = normalize_base(base_url)
    page_number == 1 ? base : "#{base}page#{page_number}/"
  end

  def normalize_base(url)
    base = url.to_s
    base = "/#{base}" unless base.start_with?("/")
    base = "#{base}/" unless base.end_with?("/")
    base
  end
end

module CategoryPagination
  module Filters
    def pagination_pages(current, total)
      CategoryPagination.nav_pages(current, total)
    end
  end
end

Liquid::Template.register_filter(CategoryPagination::Filters)
