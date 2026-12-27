require "json"
require "tmpdir"

module BookmarksRepo
  DEFAULT_REPO = "https://github.com/lesserraptor/bookmarks.git".freeze

  module_function

  def with_records(source: nil, repo: DEFAULT_REPO)
    if source
      yield load_records(data_dir_for(source))
    else
      Dir.mktmpdir("lesserraptor-bookmarks") do |tmp|
        ok = system("git", "clone", "--depth", "1", "--quiet", repo, tmp)
        raise "failed to clone #{repo}" unless ok

        yield load_records(File.join(tmp, "data"))
      end
    end
  end

  def data_dir_for(source)
    candidate = File.join(source, "data")
    return candidate if Dir.exist?(candidate)
    return source if File.basename(source) == "data" && Dir.exist?(source)

    raise "no data directory found in #{source} (expected #{candidate})"
  end

  def load_records(data_dir)
    Dir.glob(File.join(data_dir, "**", "*.json")).sort.map do |path|
      JSON.parse(File.read(path, encoding: "UTF-8"))
    end
  end
end
