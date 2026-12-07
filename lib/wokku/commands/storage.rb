# frozen_string_literal: true

# --- App data folders (persistent named Docker volumes) ---
# Object storage lives under `bucket`; this is the on-disk folder API.

register "storage", "List an app's data folders (usage: wokku storage APP)" do
  app = ARGV.shift || abort("Usage: wokku storage APP")
  Wokku::Output.render(api(:get, "/apps/#{app}/storage")) do |d|
    folders = d["folders"] || []
    if folders.empty?
      puts "No data folders."
    else
      Wokku::Output.table(folders, headers: %w[path source volume])
      puts "Paid disk: #{d['volume_disk_gb']} GB · Used: #{d['volume_used_gb']} GB"
    end
  end
end

register "storage:add", "Add a persistent data folder (usage: wokku storage:add APP PATH)" do
  app = ARGV.shift || abort("Usage: wokku storage:add APP PATH")
  path = ARGV.shift || abort("Usage: wokku storage:add APP PATH")
  Wokku::Output.render(api(:post, "/apps/#{app}/storage", { path: path })) { |d| puts d["message"] }
end

register "storage:remove", "Remove a data folder (usage: wokku storage:remove APP PATH)" do
  app = ARGV.shift || abort("Usage: wokku storage:remove APP PATH")
  path = ARGV.shift || abort("Usage: wokku storage:remove APP PATH")
  Wokku::Output.render(api(:delete, "/apps/#{app}/storage?path=#{URI.encode_www_form_component(path)}")) { |d| puts d["message"] }
end
