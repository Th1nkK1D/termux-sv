# wakapi

[Wakapi](https://github.com/muety/wakapi) coding statistics (WakaTime-compatible backend), built
with Termux's Go (pure Go SQLite, no CGO). Listens on `127.0.0.1:3333` and is reached over the
tailnet through Caddy at `https://wakapi.ts.<domain>` ([details](../caddy/)). Signup is disabled.

| Path | What |
|---|---|
| `$PREFIX/opt/wakapi/wakapi` | The built binary |
| `wakapi/install.sh` | Clones a release tag, builds it and installs the binary |
| `~/.config/wakapi/env` | `WAKAPI_PASSWORD_SALT=...` and `WAKAPI_PUBLIC_URL=https://wakapi.ts.<domain>` (mode 600, not in git) |
| `~/.local/share/wakapi/wakapi_db.db` | Data (SQLite). Back it up; wakapi migrates the schema on start |

`WAKAPI_PASSWORD_SALT` must be exactly the one the database was created with, or passwords stop
working (API keys keep working). The other settings are in `run`; two are worth knowing:

- `WAKAPI_ALLOW_SIGNUP=false`: no new users. Allow it once to start from an empty database.
- `WAKAPI_HEARTBEAT_MAX_AGE=720h` (default 168h): older heartbeats are rejected with
  `400 no valid heartbeat object given`, and `wakatime-cli` then stops its offline sync. The Claude
  Code plugin backfills old transcripts, so the limit is raised.

## Client setup

In `~/.wakatime.cfg` on every machine that sends heartbeats:

```ini
[settings]
api_url = https://wakapi.ts.<domain>/api
api_key = <key from the wakapi settings page>
```

`wakatime-cli` queues heartbeats while wakapi is unreachable and sends them later. A machine is
named by its hostname; set `hostname = <name>` under `[settings]` to change it.

### On the phone

- Use `api_url = http://127.0.0.1:3333/api`. The Go `wakatime-cli` can't resolve DNS on Android (no
  `/etc/resolv.conf`, it asks `[::1]:53`), so the tailnet name fails and heartbeats pile up in
  `~/.wakatime/offline_heartbeats.bdb`.
- The Claude Code wakatime plugin's `scripts/run` starts with `#!/usr/bin/env sh`, and Termux has no
  `/usr/bin/env`, so every hook fails with "No such file or directory". Change line 1 of
  `~/.claude/plugins/cache/wakatime/claude-code-wakatime/<version>/scripts/run` to
  `#!/data/data/com.termux/files/usr/bin/sh`. A plugin update brings the problem back.

## Move data from another instance (SQLite)

The old and new instance must both use SQLite, and the new wakapi must not be older than the old one.

```sh
# old machine: stop wakapi so the file is consistent, then copy it (no -wal/-shm files should remain)
scp -P 8022 wakapi_db.db <phone>:.local/share/wakapi/wakapi_db.db
# phone: salt and public URL, then start
mkdir -p ~/.config/wakapi && chmod 700 ~/.config/wakapi
printf 'WAKAPI_PASSWORD_SALT=%s\nWAKAPI_PUBLIC_URL=%s\n' '<old salt>' 'https://wakapi.ts.<domain>' > ~/.config/wakapi/env
chmod 600 ~/.config/wakapi/env
sv restart wakapi
```

Keep the old database until the phone has run for a while.

## Rename a machine

Wakapi has no UI for it, and old heartbeats keep the name they were sent with. With wakapi stopped,
back up the database and rename the rows (the machine is not part of the heartbeat dedup hash):

```sh
sv stop wakapi
cp -p ~/.local/share/wakapi/wakapi_db.db ~/.local/share/wakapi/wakapi_db.db.bak
python3 - <<'PY'
import sqlite3, os
c = sqlite3.connect(os.path.expanduser('~/.local/share/wakapi/wakapi_db.db'))
for t in ('heartbeats', 'durations'):
    c.execute(f"update {t} set machine = ? where machine = ?", ('<new>', '<old>'))
c.commit()
PY
sv start wakapi
```

Delete the `.bak` once the dashboard looks right.

Projects work the same way (`set project = ?`). The Claude Code plugin names its project after the
repo folder and ignores `[projectmap]` in `~/.wakatime.cfg`, so to rename it for new heartbeats too,
add an alias in wakapi's Settings → Aliases (here: project `service` → `termux-sv`).

## Update

```sh
$SVDIR/wakapi/install.sh          # pinned version (default in the script)
$SVDIR/wakapi/install.sh 2.19.0   # another release tag
sv restart wakapi
```

Find newer tags at https://github.com/muety/wakapi/releases and bump the pinned default in
`install.sh` once it works. Back up `wakapi_db.db` before a version jump. Roll back by installing
the previous tag and restoring the backup (the schema is migrated forward on start).

## Check

```sh
sv status wakapi
curl -s http://127.0.0.1:3333/api/health          # app=1 and db=1
tail -n 30 $LOGDIR/sv/wakapi/current
```
