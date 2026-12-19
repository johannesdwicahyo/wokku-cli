# frozen_string_literal: true

# --- Health-checked deploys ---

HEALTH_SET_USAGE = "Usage: wokku health:set APP auto|off|/path"

def print_health_state(data)
  d = data.is_a?(Hash) ? data : {}
  line =
    case d["health_check_mode"]
    when "path" then "path #{d['health_check_path']}"
    when "off"
      at = d["health_check_fallback_at"].to_s[0, 10]
      at.empty? ? "off" : "off (turned off automatically on #{at}: #{d['health_check_fallback_reason']})"
    else "auto"
    end
  Wokku::Output.status "health check: #{line}"
end

register "health", "Show an app's health check (usage: wokku health APP)" do
  id = ARGV.shift || abort("Usage: wokku health APP")
  data = api(:get, "/apps/#{id}")
  Wokku::Output.render(data) { |d| print_health_state(d) }
end

register "health:set", "Set an app's health check (usage: wokku health:set APP auto|off|/path)" do
  id = ARGV.shift || abort(HEALTH_SET_USAGE)
  value = ARGV.shift || abort(HEALTH_SET_USAGE)
  body =
    if %w[auto off].include?(value) then { health_check_mode: value }
    elsif value.start_with?("/") then { health_check_mode: "path", health_check_path: value }
    else abort(HEALTH_SET_USAGE)
    end
  data = api(:patch, "/apps/#{id}", body)
  Wokku::Output.render(data) do |d|
    print_health_state(d)
    Wokku::Output.status "takes effect on the next deploy or restart"
  end
end
