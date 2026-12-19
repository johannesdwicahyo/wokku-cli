# wokku-cli

CLI for [Wokku Cloud](https://wokku.cloud) — deploy and manage apps, databases, domains, and SSH keys.

> **Wokku Cloud only.** This CLI talks to the Wokku REST API, which ships only with the managed Wokku Cloud product. The open-source Wokku web UI ([github.com/johannesdwicahyo/wokku](https://github.com/johannesdwicahyo/wokku)) does not expose `/api/v1`, so the CLI cannot point at a self-hosted Wokku install. Self-host users should use the web UI directly, or `ssh dokku@your-host` for command-line operations.

## Install

```sh
gem install wokku-cli
```

Or via Homebrew:

```sh
brew install johannesdwicahyo/tap/wokku
```

## Quick start

```sh
wokku auth:login
wokku apps
wokku apps:create myapp
wokku ps:restart myapp
wokku logs myapp -f
```

## Commands

Run `wokku --help` for the full list. ~30 first-class commands today, grouped:

- **Apps:** `apps`, `apps:create`, `apps:destroy`, `apps:info`, `apps:transfer`
- **Process:** `ps`, `ps:start/stop/restart/scale/rebuild`, `redeploy`
- **Config:** `config`, `config:set`, `config:get`, `config:unset`, `config:export`
- **Domains + SSL:** `domains`, `domains:add/remove/clear`, `certs:enable`, `certs:disable`
- **Databases:** `databases`, `databases:create/destroy/link/unlink/info`, `backups`, `backups:create/restore` (`backups:restore DB BACKUP_ID --to-copy` restores into a temporary 24 h copy instead of overwriting)
- **Object storage:** `bucket`, `bucket:create/resize/rotate/destroy`
- **Data folders:** `storage`, `storage:add`, `storage:remove` (persistent folders inside the app, e.g. `wokku storage:add myapp /app/uploads`; removing a folder keeps its data)
- **Log drains:** `drains APP`, `drains:add APP URL [--token TOKEN]`, `drains:remove APP DRAIN_ID` (forward logs to an `https://` or `syslog+tls://` endpoint; the URL is shown masked and the token is never shown)
- **Errors:** `errors APP [--all]`, `errors:show ID`, `errors:resolve ID`, `errors:ignore ID` (Sentry-compatible error tracking; apps get `SENTRY_DSN` automatically)
- **Health checks:** `health APP`, `health:set APP auto|off|/path` (deploys wait until the new version answers)
- **Monitor:** `monitor APP [--range 24h|7d|30d]` (requests, latency, 5xx %, open traffic alerts, slow URLs)
- **SSH keys:** `ssh-keys`, `ssh-keys:add/remove`
- **Servers:** `servers`, `servers:info`, `servers:default` (multi-Dokku-host installs)
- **Teams:** `teams`, `teams:create`, `teams:members`, `teams:members:add/remove/role`, `teams:invitations`, `teams:invitations:accept/decline`
- **Logs:** `wokku logs APP --follow [--tail N]`
- **Run:** `wokku run APP -- COMMAND` (one-off in a fresh container; add `-it` for an interactive console)

## Global flags

- `--json` — machine-readable JSON output (read commands only)
- `--quiet` / `-q` — suppress success messages and hints
- `--server NAME` — target a specific Dokku host on multi-server installs (default: your account's primary)

## Configuration

Set once and forget:

```sh
export WOKKU_API_TOKEN=...   # from wokku.cloud/dashboard/profile
```

The API endpoint is fixed to `https://wokku.cloud/api/v1` and is not configurable (Wokku is managed-cloud only).

## What's New in v0.2.0 (May 2026)

- `apps:transfer` for moving an app between teams
- `--quiet` flag now also suppresses progress bars (not just success lines) — friendlier in scripts
- `wokku do` exit codes pass through correctly when wrapped in pipelines (was previously masked to 0)
- Multi-server defaults — `wokku servers:default` persists per-account, not per-shell

## License

MIT — see [LICENSE](LICENSE).
