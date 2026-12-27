require "json"

module FrontMatter
  module_function

  def render(data, body = "")
    lines = ["---"]
    data.each do |key, value|
      lines << "#{key}: #{scalar(value)}"
    end
    lines << "---"
    lines << ""
    lines << body.to_s unless body.to_s.empty?
    lines.join("\n") + "\n"
  end

  def scalar(value)
    case value
    when Array
      "[" + value.map { |item| scalar(item) }.join(", ") + "]"
    when String
      JSON.generate(value)
    when NilClass
      "null"
    when Numeric, TrueClass, FalseClass
      value.to_s
    else
      JSON.generate(value.to_s)
    end
  end
end
