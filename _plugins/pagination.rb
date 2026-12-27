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
      "previous_page_path" => previous_path,
      "next_page_path" => next_path,
    }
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
