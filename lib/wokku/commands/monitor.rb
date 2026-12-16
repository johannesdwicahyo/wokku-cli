# frozen_string_literal: true

# --- App HTTP request monitor (req-rate, latency, error %, traffic alerts) ---

register "monitor", "Show request totals, 5xx %, open alerts and slow URLs (usage: wokku monitor APP [--range 24h|7d|30d])" do
  usage = "Usage: wokku monitor APP [--range 24h|7d|30d]"
  range = "24h"
  if (i = ARGV.index("--range"))
    range = ARGV.delete_at(i + 1)
    ARGV.delete_at(i)
    abort(usage) unless %w[24h 7d 30d].include?(range)
  end
  id = ARGV.shift || abort(usage)
  data = api(:get, "/apps/#{id}/monitor?range=#{range}")

  Wokku::Output.render(data) do |d|
    d = {} unless d.is_a?(Hash)
    Array(d["open_alerts"]).each { |a| puts "ALERT #{a['kind']} since #{a['opened_at']}" }

    totals = d["totals"] || {}
    next puts("no requests in the last 24h") if totals["req_count"].to_i.zero?

    puts "req: #{totals['req_count']}"
    puts "rpm: #{totals['rpm']}"
    puts "p50: #{totals['p50_ms']}ms"
    puts "p95: #{totals['p95_ms']}ms"
    puts "error rate: #{((totals['error_rate'].to_f * 100).round(2))}%"

    series = Array(d["series"])
    classified = series.sum { |p| %w[count_2xx count_3xx error_4xx error_5xx].sum { p[_1].to_i } }
    puts "5xx: #{(series.sum { _1['error_5xx'].to_i } * 100.0 / classified).round(1)}% (#{d['range'] || range})" if classified.positive?

    slow = Array(d["recent_slow"]).first(3)
    if slow.any?
      puts ""
      puts "top slow:"
      slow.each do |s|
        puts "  #{s['method']} #{s['path']} #{s['response_time_ms']}ms (#{s['status']})"
      end
    end
  end
end
