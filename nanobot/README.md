# nanobot on Termux

[nanobot](https://github.com/HKUDS/nanobot) (`nanobot-ai` from PyPI) running natively on Termux, no proot. It runs as a `termux-services` service and serves the WebUI on port 8765.

## Layout

| Path | What |
|---|---|
| `$PREFIX/opt/nanobot/venv/` | Python venv (`--system-site-packages`) holding nanobot |
| `nanobot/install.sh` | Creates the venv from `requirements.lock` and applies the patches |
| `nanobot/requirements.lock` | Known-good package versions (`pip freeze --local`) |
| `nanobot/update.sh` | Update script (backup, upgrade, patch, restart, rollback) |
| `nanobot/patches/` | Local patches to nanobot source, applied by `update.sh` |
| `~/.local/share/nanobot/backups/` | Config/workspace backups made by `update.sh` (private, keeps last 5) |
| `~/.local/share/nanobot/update.log` | Log of update runs |
| `~/.nanobot/config.json` | Config. Contains the Anthropic API key and WebUI password. Mode 600. |
| `~/.nanobot/workspace/` | Agent workspace, memory, sessions |
| `$PREFIX/var/service/nanobot/` | runit service (`run` and `log/run`) |
| `$PREFIX/var/log/sv/nanobot/current` | Service log |

The venv is not relocatable (absolute paths are baked into its scripts). If it moves, delete it and run `install.sh` again (see Rebuild).

## Config

- Provider `anthropic`, model `anthropic/claude-sonnet-5-5`, set in `~/.nanobot/config.json` under `agents.defaults`.
- The API key is `providers.anthropic.apiKey`, stored as plaintext in the config. Keep the file at mode 600 and out of any repo or shared backup.
- WebUI: `channels.websocket` has `host: 127.0.0.1`, `port: 8765`, `websocketRequiresToken: true` and a `tokenIssueSecret` (the login password). To read the password: `grep tokenIssueSecret ~/.nanobot/config.json`.
- The config is read at startup. Restart the service after editing it.

Check it with `$PREFIX/opt/nanobot/venv/bin/nanobot status`.

## Service

The service runs `nanobot gateway --foreground`, which serves the gateway and the bundled WebUI.

```
sv status nanobot
sv restart nanobot
sv down nanobot                           # stop (returns after reboot)
sv up nanobot                             # start
tail -f $PREFIX/var/log/sv/nanobot/current
```

Autostart: there is no `down` file in the service dir, so it starts whenever `service-daemon` starts. `~/.termux/boot/startup` (Termux:Boot) takes a wake-lock and starts `service-daemon` on boot. To disable autostart: `touch $PREFIX/var/service/nanobot/down` (or `sv-disable nanobot`). Remove that file or run `sv-enable nanobot` to turn it back on.

Do not run `nanobot webui` or `nanobot gateway` by hand while the service is running; they compete for ports 8765 and 18790.

## Accessing the WebUI

- On the phone: `http://127.0.0.1:8765/`
- Over Tailscale: `https://nanobot.ts.<domain>/` (through Caddy, see `../caddy/README.md`), then enter the WebUI password.

The WebUI listens on localhost only, so it is not reachable from Wi-Fi or mobile networks; tailnet devices reach it over HTTPS through Caddy. HTTPS also makes browser notifications work. Do not set the host back to `0.0.0.0`: the WebUI can run shell commands and read files on the phone.


## Update

```
$SVDIR/nanobot/update.sh            # latest release
$SVDIR/nanobot/update.sh 0.4.1      # pin a version, also the way to roll back by hand
```

It will:

1. Back up `~/.nanobot` (without logs) to `~/.local/share/nanobot/backups/`.
2. Stop the service.
3. `pip install --upgrade nanobot-ai`.
4. Apply the Termux patches (below).
5. Run `pip check`.
6. Start the service and wait up to 60 s for the health endpoint (`http://127.0.0.1:18790/health`) to report ready.
7. If unhealthy, reinstall the previous version, re-apply patches, restart, and exit non-zero.

nanobot is pre-1.0, so read the release notes and the "Version Migration Notes" in `docs/updating.md` upstream before a big jump.

To restore a backup: `sv down nanobot`, then `tar xzf ~/.local/share/nanobot/backups/<file> -C ~`, then `sv up nanobot`.

## Check

```sh
sv status nanobot
curl -s http://127.0.0.1:18790/health                 # ready (update.sh waits for this)
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8765/   # 200, WebUI
$PREFIX/opt/nanobot/venv/bin/nanobot status
grep -c WARNING ~/.local/share/nanobot/update.log     # then read the last run: a patch WARNING means a patch is inactive
$PREFIX/opt/nanobot/venv/bin/python -c 'import watchfiles, cryptography.hazmat.bindings._rust'   # no "cannot locate symbol"
tail -n 30 $PREFIX/var/log/sv/nanobot/current
```

## Termux patches and quirks

- **`watchfiles` and `cryptography` are rebuilt from source.** Their prebuilt Android wheels are not linked to `libpython`, so the gateway crashes with `cannot locate symbol "PyExc_RuntimeError"` (watchfiles), or the websocket channel fails with `cannot locate symbol "PyLong_Type"` and health never reports ready (cryptography). `update.sh` (`rebuild_against_libpython`) detects a failing import and rebuilds the installed version with `RUSTFLAGS="-C link-arg=-L$PREFIX/lib -C link-arg=-lpython3.14"` and `--no-cache-dir --no-binary <pkg>` (pip otherwise reuses the cached bad wheel). If the Python minor version changes, the script derives the right `-lpythonX.Y` itself. The cryptography build takes about 3 minutes.
- **cryptography normally comes from Termux** (`python-cryptography`, through system site-packages). When `pkg upgrade` moves it past a pin in the venv (pyOpenSSL 26.4 needs `cryptography<51`, system went to 51.0.1), the next pip install puts the Android wheel into the venv, and it needs the rebuild above. It is in `requirements.lock` for that reason.
- **No rollback across a session DB migration.** A new version may migrate `~/.nanobot/sessions/*/sessions.sqlite3` on first start (0.5.0: schema 6 to 7), and older versions then crash with `unsupported session database schema: N`. `update.sh`'s automatic rollback cannot help once the migration has run. Fix forward. To really go back, stop the service and restore the pre-update backup *including* its `sessions.sqlite3` (extracting the tarball overwrites that file; remove the newer `-wal`/`-shm` files next to it first).
- **`perl` is needed to build `rfc3161-client`** (a `sigstore` dependency), which compiles a bundled OpenSSL.
- **Exec deny patterns are patched in.** Upstream only applies `tools.exec.denyPatterns` (and the hardcoded deny list: `rm -rf`, `dd if=`, `shutdown`...) when `restrictToWorkspace` is on. `patches/exec_guard.py` makes `ShellTool` always run the guard. `update.sh` re-applies it after every upgrade or rollback. If upstream changes that code it prints a WARNING and the deny list is inactive until the patch is updated. Check with a command that matches a deny pattern, for example `ls ~/.ssh`: expect "blocked by deny pattern filter". Revert by reinstalling: `pip install --force-reinstall --no-deps nanobot-ai==<version>`.
- **Anthropic thinking blocks are not replayed.** Signed thinking blocks are bound to the original tools/prefix, so sending them back after the tools list changes causes a 400. `patches/anthropic_thinking.py` makes `anthropic_provider.py` skip them. `update.sh` re-applies it after every upgrade or rollback, and prints a WARNING if upstream changed that code (then 400 errors may return).
- **No native terminal UI.** `nanobot agent` complains that no TUI archive exists for this platform. Use `nanobot agent --classic`, or the WebUI.
- **No `/usr/bin/env` on Termux**, so scripts here use the full `#!/data/data/com.termux/files/usr/bin/bash` shebang.

Add new patches as functions in `update.sh` and call them from `apply_patches`.

## Rebuild from scratch

```
$SVDIR/nanobot/install.sh             # venv from requirements.lock + patches (slow: compiles)
$PREFIX/opt/nanobot/venv/bin/nanobot onboard     # only if ~/.nanobot does not exist
sv restart nanobot
```

After an update, refresh the lock so a rebuild gets the same versions:
`$PREFIX/opt/nanobot/venv/bin/pip freeze --local > $SVDIR/nanobot/requirements.lock`
