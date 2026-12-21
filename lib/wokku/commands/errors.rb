# frozen_string_literal: true

# --- Error tracking (wokkud errors: Sentry-compatible issues per app) ---
# Event payloads are untrusted, arbitrarily shaped JSON; every reader below tolerates any shape.

def errors_hash(v) = v.is_a?(Hash) ? v : {}
def errors_list(v) = v.is_a?(Array) ? v : []

register "errors", "List an app's open errors (usage: wokku errors APP [--all])" do
  all = ARGV.delete("--all")
  app = ARGV.shift || abort("Usage: wokku errors APP [--all]")
  issues = all ? api(:get, "/apps/#{app}/issues") : api(:get, "/apps/#{app}/issues?status=open")
  Wokku::Output.render(issues) do |list|
    next puts(all ? "No errors." : "No open errors.") if list.empty?

    rows = list.map do |i|
      # ponytail: full id, not 8 chars — errors:show/resolve need the full UUID (the API has no prefix lookup).
      { "id" => i["id"], "status" => i["status"], "count" => i["event_count"], "24h" => i["count_24h"],
        "release" => i["first_release"] && "v#{i['first_release']}", "last seen" => i["last_seen_at"],
        "title" => i["title"] }
    end
    Wokku::Output.table(rows, headers: ["id", "count", "24h", "release", "last seen", *("status" if all), "title"])
  end
end

register "errors:show", "Show one error with its stack trace (usage: wokku errors:show ID)" do
  id = ARGV.shift || abort("Usage: wokku errors:show ID")
  Wokku::Output.render(api(:get, "/issues/#{id}")) do |i|
    puts i["title"], i["culprit"].to_s
    puts "Status: #{i['status']}  Events: #{i['event_count']}  Last 24h: #{i['count_24h']}  Last seen: #{i['last_seen_at']}"
    event = i["latest_event"]
    next puts("\nNo stored event (old samples are pruned).") unless event.is_a?(Hash)

    errors_list(errors_hash(event["exception"])["values"]).each do |ex|
      ex = errors_hash(ex)
      puts "\n#{ex['type']}: #{ex['value']}"
      frames = errors_list(errors_hash(ex["stacktrace"])["frames"]).select { |f| f.is_a?(Hash) && f["in_app"] == true }
      frames.reverse.first(20).each do |f|
        puts "  #{[ f['filename'] || f['abs_path'], f['lineno'] ].compact.join(':')}#{" in #{f['function']}" if f['function']}"
        errors_list(f["pre_context"]).each { |l| puts "      #{l}" }
        puts "    > #{f['context_line']}" if f["context_line"]
        errors_list(f["post_context"]).each { |l| puts "      #{l}" }
      end
    end
    puts
    puts "Release: #{event['release']}" if event["release"]
    puts "Event: #{event['event_id']}" if event["event_id"]
  end
end

def set_error_status(verb, status)
  id = ARGV.shift || abort("Usage: wokku errors:#{verb} ID")
  Wokku::Output.render(api(:patch, "/issues/#{id}", { status: status })) do |i|
    Wokku::Output.status "#{status.capitalize} #{i['title']}"
  end
end

register "errors:resolve", "Resolve an error (usage: wokku errors:resolve ID)" do
  set_error_status("resolve", "resolved")
end

register "errors:ignore", "Ignore an error (usage: wokku errors:ignore ID)" do
  set_error_status("ignore", "ignored")
end
