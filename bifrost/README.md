# Bifrost on Termux

[Bifrost](https://github.com/maximhq/bifrost) (Go LLM gateway with web UI) built natively for Termux (android/arm64).

## Layout

| Path | What |
|---|---|
| `$PREFIX/opt/bifrost/bifrost-http` | The built binary (UI embedded) |
| `$SVDIR/bifrost/build.sh` | Builds from the clone and installs the binary |
| `~/repositories/bifrost/` | Upstream clone (`main` branch). Build intermediates go in its gitignored `tmp/`. |
| `~/.local/share/bifrost/` | Runtime data: `config.db`, `logs.db` |
| `~/.config/bifrost/setup_token` | Setup token, read by `run` into `BIFROST_SETUP_TOKEN` |

## Run (sv service)

Managed by termux-services (runit). Service dir: `$PREFIX/var/service/bifrost/`
(`run` execs the binary below, `log/run` uses svlogd like the other services).

```sh
sv status bifrost      # state and uptime
sv up bifrost          # start
sv down bifrost        # stop (stays down)
sv restart bifrost     # restart, e.g. after build.sh
sv-enable bifrost      # enable autostart (done), sv-disable bifrost to undo
tail -f $PREFIX/var/log/sv/bifrost/current   # logs
```

Command the service runs (can also be run by hand when the service is down):

```sh
BIFROST_SETUP_TOKEN="$(cat ~/.config/bifrost/setup_token)" \
  $PREFIX/opt/bifrost/bifrost-http -app-dir ~/.local/share/bifrost -port 8080 -host 127.0.0.1
```

- Listens on localhost only. From the tailnet: `https://bifrost.ts.<domain>` (through Caddy, see `../caddy/README.md`).
- UI: http://127.0.0.1:8080, health: `/health`, OpenAI-compatible API: `/v1/...`
- First start takes about 30 s (model-catalog and MCP-library sync), and then the port opens.
- Uses roughly 470 MB RSS.
- If the service crash-loops with `bind: address already in use`, a manually started
  instance still holds the port. Find it with `pgrep -f '^/data/data/com.termux/files/usr/opt/bifrost/bifrost-http'`
  and kill it. `pgrep -x` and `pkill -f` are unreliable here: `-x` misses the process, and `-f` can match your own shell.
- Add providers and keys in the UI.

## Update

```sh
$SVDIR/bifrost/build.sh          # rebuild from the current checkout
$SVDIR/bifrost/build.sh --pull   # git pull --ff-only first (clones if missing)
DEST=/tmp/x $SVDIR/bifrost/build.sh   # test build, live binary untouched
```

Takes about 20 s with a warm Go cache; after a Go upgrade the cache is cold and it takes about
10 minutes. The binary is replaced atomically, so it is safe while Bifrost is running, but run
`sv restart bifrost` to use the new build. `sv restart` may print `timeout: ... got TERM` because
Bifrost takes longer than 7 s to stop; it still restarts (check the pid and uptime changed).

Requires `pkg install golang clang nodejs`. Upstream needs Go 1.27+.

## Check

```sh
sv status bifrost                       # up, uptime not resetting
curl -s http://127.0.0.1:8080/health    # 200; allow about 30 s after a restart
tail -n 30 $LOGDIR/sv/bifrost/current
```

## Why the build isn't plain `make build`

Workarounds for Termux that `build.sh` applies:

1. **`/usr/bin/env` doesn't exist.** `make` and node `.bin` shims fail with "bad interpreter".
   The script calls `node node_modules/vite/bin/vite.js` directly and does not use make.
2. **UI is embedded.** `transports/bifrost-http/ui` (`go:embed`) is filled from `ui/out`.
3. **The branch needs unreleased sibling modules** (`core`, `framework`, `plugins/*`). The script
   creates a local `go.work` (what `make setup-workspace` does).
4. **Link error** `github.com/wlynxg/anet: invalid reference to net.zoneCache`. Fixed with
   `-ldflags=-checklinkname=0`.
5. `CGO_ENABLED=1` is needed for SQLite (`mattn/go-sqlite3`).

## Notes

- `config.db` stores the absolute path of `logs.db` (table `config_log_store`). If the data folder moves, update that row while the service is stopped, or Bifrost keeps writing logs to the old path.

- `go.work` and `go.work.sum` in the clone are generated and recreated on every build.
- Nothing from the clone's tracked files is modified.

## GitHub remote MCP server

Uses GitHub's hosted server (`https://api.githubcopilot.com/mcp/`) as a Bifrost MCP client with
a fine-grained PAT in an `Authorization: Bearer` header.

Set the client's **Max Protocol Version** to `2025-11-25` (MCP Servers, edit the client,
Sync & Timeouts). With the default `auto` Bifrost negotiates `2026-07-28`, under which GitHub
requires `Mcp-Method` / `Mcp-Param-<arg>` headers (SEP-2243) and every tool call that takes `owner`
fails with `header mismatch: missing Mcp-Param-owner header`.
