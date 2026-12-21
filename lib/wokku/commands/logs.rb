# frozen_string_literal: true

# --- Logs ---
register "logs", "View logs (usage: wokku logs APP [--lines N] [--follow|-f])" do
  id = ARGV.shift || abort("Usage: wokku logs APP")
  lines = 100
  follow = false
  while arg = ARGV.shift
    case arg
    when "--lines"        then lines = ARGV.shift.to_i
    when "--follow", "-f" then follow = true
    end
  end

  if follow
    Wokku.api_client.stream(:get, "/apps/#{id}/logs?follow=1") do |chunk|
      $stdout.write(chunk)
      $stdout.flush
    end
  else
    data = api(:get, "/apps/#{id}/logs?lines=#{lines}")
    # Durable entries are hashes ({ts, container, line, ...}); live fallback
    # entries are plain strings. Format both here so no branch puts a Hash.
    format_line = lambda do |l|
      l.is_a?(Hash) ? "#{l["ts"]} #{l["container"]} #{l["line"]}" : l.to_s
    end
    Wokku::Output.render(data) do |d|
      if d.is_a?(Array)
        d.each { |l| puts format_line.call(l) }
      elsif d.is_a?(Hash) && d["logs"].is_a?(String)
        # Live fallback (no stored lines yet): the host's raw output, one string.
        puts d["logs"]
      elsif d.is_a?(Hash) && d["logs"]
        d["logs"].each { |l| puts format_line.call(l) }
      else
        puts_json d
      end
    end
  end
end
