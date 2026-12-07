# frozen_string_literal: true

RUN_OUTPUT_CAP = 64 * 1024 unless defined?(RUN_OUTPUT_CAP)

require "shellwords"

# --- One-off command in an ephemeral container ---
# apps.run is async (202 {run_id}); poll runs.show to a terminal status.
register "run", "Run a one-off command (usage: wokku run APP [-it] -- COMMAND [ARGS...], e.g. wokku run APP -- bin/rails db:migrate; -it for an interactive console)" do
  # -it / -i -t / --interactive: a live terminal session (rails console, psql)
  # over the same socket as `wokku ps:exec -t`, instead of run-then-print.
  flags = %w[-it -ti -i -t --interactive]
  interactive = false
  interactive = true while flags.include?(ARGV.first) && ARGV.shift
  id = ARGV.shift || abort("Usage: wokku run APP [-it] -- COMMAND")
  interactive = true while flags.include?(ARGV.first) && ARGV.shift
  ARGV.shift if ARGV.first == "--"
  if interactive
    argv = ARGV.shift(ARGV.length)
    abort "Missing command. Example: wokku run APP -it -- bin/rails console" if argv.empty?
    require "wokku/commands/shell" unless defined?(Wokku::Commands::Shell)
    next Wokku::Commands::Shell.run!(mode: "exec", target_kind: :app, target: id, argv: argv, force_tty: true)
  end
  # One argument is a shell string ("a && b"); several are re-quoted so
  # `-- bin/rails runner 'puts(1)'` survives the server's /bin/sh -c.
  cmd = ARGV.length == 1 ? ARGV.first : Shellwords.join(ARGV)
  ARGV.clear
  abort "Missing command. Example: wokku run APP -- bin/rails db:migrate" if cmd.strip.empty?
  started = api(:post, "/apps/#{id}/run", { command: cmd })
  run_id = started.is_a?(Hash) && started["run_id"]
  abort "Unexpected response: #{started.inspect[0..200]}" unless run_id
  $stderr.puts "Run #{run_id} started — check later with: wokku run:status #{id} #{run_id}"
  final = poll_until("/apps/#{id}/runs/#{run_id}", attempts: 300, interval: 2) { |d| d.is_a?(Hash) && %w[succeeded failed].include?(d["status"].to_s) }
  abort "Still running after 10 minutes. Check: wokku run:status #{id} #{run_id}" unless final
  puts final["output"] if final["output"]
  # wokkud keeps only the output tail (maxRunOutputBytes = 64 KB); say so
  # instead of silently dropping the start (a piped dump loses its header).
  if final["output"].to_s.bytesize >= RUN_OUTPUT_CAP
    $stderr.puts "Note: output was cut to its last 64 KB, so only the last 64 KB is shown. For large output (a dump), write it to a file in the app or use `wokku dev`."
  end
  $stderr.puts final["error"] if final["error"]
  exit (final["exit_code"] || (final["status"] == "succeeded" ? 0 : 1)).to_i
end

register "run:status", "Show a one-off run (usage: wokku run:status APP RUN_ID)" do
  id = ARGV.shift || abort("Usage: wokku run:status APP RUN_ID")
  run_id = ARGV.shift || abort("Missing RUN_ID")
  data = api(:get, "/apps/#{id}/runs/#{run_id}")
  Wokku::Output.render(data) { |d| puts_json d }
end
