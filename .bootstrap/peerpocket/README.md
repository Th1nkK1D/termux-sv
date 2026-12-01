# peerpocket

Relay server for [PeerPocket](https://github.com/Th1nkK1D/peerpocket), a peer-to-peer expense
tracker PWA. A prebuilt Node bundle (`server.js`, plus `stats.js` for usage stats), served on port 3000
and exposed through the cloudflared tunnel.

| Path | What |
|---|---|
| `$PREFIX/opt/peerpocket/server.js`, `stats.js` | The deployed bundle |
| `~/.local/share/peerpocket/usage.db` | Usage stats (SQLite via `node:sqlite`), passed as `STATS_DB` |

Needs `pkg install nodejs` (Node with `node:sqlite`).

## Deploy / update

Built from the [peerpocket repo](https://github.com/Th1nkK1D/peerpocket) on another machine and
copied here with rsync (my own step; the repo has no deploy script):

```sh
cd server && bun run build          # -> server/dist/server.js, server/dist/stats.js
rsync -av dist/server.js dist/stats.js <phone>:/data/data/com.termux/files/usr/opt/peerpocket/
ssh <phone> sv restart peerpocket
```

The service definition is this repo's `peerpocket/run`. The repo's
`server/deploy/termux-service` is an older copy with the pre-move paths (`~/peerpocket/`).

Read the usage stats:

```sh
node $PREFIX/opt/peerpocket/stats.js ~/.local/share/peerpocket/usage.db
```
