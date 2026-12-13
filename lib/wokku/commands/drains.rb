# frozen_string_literal: true

# --- Log drains (forward an app's logs to an external HTTPS / syslog+tls sink) ---
# The API only ever returns a masked URL and never the token; we never print the token either.

register "drains", "List an app's log drains (usage: wokku drains APP)" do
  app = ARGV.shift || abort("Usage: wokku drains APP")
  Wokku::Output.render(api(:get, "/apps/#{app}/log_drains")) do |drains|
    if drains.empty?
      puts "No log drains."
    else
      rows = drains.map { |d| d.merge("last_success" => d["last_success_at"]) }
      Wokku::Output.table(rows, headers: %w[id kind url last_error last_success])
    end
  end
end

register "drains:add", "Add a log drain (usage: wokku drains:add APP URL [--token TOKEN] [--kind https|syslog])" do
  usage = "Usage: wokku drains:add APP URL [--token TOKEN] [--kind https|syslog]"
  app = ARGV.shift || abort(usage)
  url = ARGV.shift || abort(usage)
  body = { url: url }
  while (flag = ARGV.shift)
    case flag
    when "--token" then body[:token] = ARGV.shift || abort("--token needs a value")
    when "--kind"  then body[:kind] = ARGV.shift || abort("--kind needs a value")
    else abort usage
    end
  end
  Wokku::Output.render(api(:post, "/apps/#{app}/log_drains", body)) do |d|
    Wokku::Output.status "Added log drain #{d['id']} (#{d['kind']}): #{d['url']}"
  end
end

register "drains:remove", "Remove a log drain (usage: wokku drains:remove APP DRAIN_ID)" do
  app = ARGV.shift || abort("Usage: wokku drains:remove APP DRAIN_ID")
  id = ARGV.shift || abort("Usage: wokku drains:remove APP DRAIN_ID")
  list = api(:get, "/apps/#{app}/log_drains")
  abort("No log drain '#{id}' on app #{app}") unless list.is_a?(Array) && list.any? { |d| d["id"] == id }
  res = api(:delete, "/apps/#{app}/log_drains/#{id}")
  # The server answers 200 {message} or 204 (empty body); normalise for --json.
  Wokku::Output.render(res.is_a?(Hash) && res.any? ? res : { "id" => id, "removed" => true }) do
    Wokku::Output.status "Removed log drain #{id}"
  end
end
