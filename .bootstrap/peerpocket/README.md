# peerpocket

Prebuilt Node bundle (`server.js`, plus `stats.js` for usage stats), served on port 3000
and exposed through the cloudflared tunnel.

| Path | What |
|---|---|
| `$PREFIX/opt/peerpocket/server.js`, `stats.js` | The deployed bundle |
| `~/.local/share/peerpocket/usage.db` | Usage stats (SQLite via `node:sqlite`), passed as `STATS_DB` |

Needs `pkg install nodejs` (Node with `node:sqlite`).

## Deploy / update

The bundle is built on another machine and pushed here with rsync, by a script that lives with
the peerpocket source (not on this device). Point that script at the new location:

```sh
rsync -av dist/server.js dist/stats.js <phone>:/data/data/com.termux/files/usr/opt/peerpocket/
ssh <phone> sv restart peerpocket
```

Before the move to `$PREFIX/opt` it deployed to `~/peerpocket/`. Anything still sent there is
not served.

Read the usage stats:

```sh
node $PREFIX/opt/peerpocket/stats.js ~/.local/share/peerpocket/usage.db
```
