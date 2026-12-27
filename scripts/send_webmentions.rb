#!/usr/bin/env ruby
require "optparse"
require "time"
require_relative "lib/webmentions"
require_relative "lib/outgoing_webmentions"

options = {
  site: "_site",
  state: "_data/sent_webmentions.yml",
  seed: false,
  dry_run: false,
  delay: 1.0,
  strict: false,
}

OptionParser.new do |opts|
  opts.banner = "Usage: bundle exec ruby scripts/send_webmentions.rb [options]"
  opts.on("--site DIR", "Built site directory (default: _site)") { |value| options[:site] = value }
  opts.on("--state PATH", "Delivery state YAML (default: _data/sent_webmentions.yml)") { |value| options[:state] = value }
  opts.on("--seed", "Record current links as already handled without sending") { options[:seed] = true }
  opts.on("--dry-run", "Show what would be sent without network requests or writes") { options[:dry_run] = true }
  opts.on("--delay SECONDS", Float, "Delay between delivery attempts (default: 1.0)") { |value| options[:delay] = value }
  opts.on("--strict", "Exit non-zero if any delivery fails or is rejected") { options[:strict] = true }
end.parse!

begin
  site = Webmentions.load_site(Dir.pwd)
  post_urls = Webmentions.post_urls(site)
  entries = OutgoingWebmentions.extract_entries(options[:site], allowed_sources: post_urls)
  state = OutgoingWebmentions.load_state(options[:state])
  now = Time.now.utc
  changed = false
  attempted = 0
  sent = 0
  seeded = 0
  problems = []

  entries.each do |entry|
    source = entry["source"]
    entry["targets"].each do |target|
      record = state.dig(source, target)
      next if OutgoingWebmentions.already_processed?(record, now: now)

      if options[:seed]
        next if record

        state[source] ||= {}
        state[source][target] = { "status" => "seeded" }
        changed = true
        seeded += 1
        next
      end

      if options[:dry_run]
        puts "Would send webmention: #{source} -> #{target}"
        next
      end

      result = begin
        OutgoingWebmentions.deliver(source, target, now: now)
      rescue StandardError => e
        {
          "status" => "failed",
          "attempted_at" => now.iso8601,
          "error" => "#{e.class}: #{e.message}",
        }
      end

      state[source] ||= {}
      state[source][target] = result
      changed = true
      attempted += 1
      status = result["status"]
      sent += 1 if status == "sent"
      problems << [source, target, result] unless %w[sent no_endpoint].include?(status)
      detail = result["endpoint"] ? " via #{result['endpoint']}" : ""
      puts "#{status}: #{source} -> #{target}#{detail}"

      sleep(options[:delay]) if options[:delay].positive?
    end
  end

  if changed && !options[:dry_run]
    OutgoingWebmentions.write_state(options[:state], state)
  end

  if options[:seed]
    puts "Seeded #{seeded} current links in #{options[:state]}"
  elsif options[:dry_run]
    puts "Dry run complete"
  else
    puts "Attempted #{attempted} outgoing webmentions, sent #{sent} (state: #{options[:state]})"
  end

  if options[:strict] && !problems.empty?
    warn "#{problems.length} outgoing webmention(s) failed or were rejected"
    exit 1
  end
rescue StandardError => e
  warn "Outgoing webmention run failed: #{e.class}: #{e.message}"
  exit 1
end
