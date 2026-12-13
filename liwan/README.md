# liwan

[Liwan](https://liwan.dev) cookieless web analytics for several sites in one dashboard (projects and
entities), using the prebuilt static musl arm64 release binary. It is behind the cloudflared tunnel
(plain HTTP on loopback only) at `https://analytics.th1nkk1d.xyz`. It replaced goatcounter.

| Path | What |
|---|---|
| `$PREFIX/opt/liwan/liwan` | The installed binary |
| `liwan/install.sh` | Downloads a release and installs the binary |
| `liwan/liwan.config.toml` | Config (no secrets): public URL, `127.0.0.1:8088`, Cloudflare client-IP and country headers, DuckDB limits |
| `~/.local/share/liwan/data/` | Data (users, projects in SQLite; events in DuckDB, with a WAL file). Back it up with the service stopped |

`run` sets `SSL_CERT_FILE` because the static binary can't find Termux's CA bundle and exits at start
without it ("No CA certificates were loaded from the system").

## Add a site

Dashboard → create an entity (and a project to view it in), then put its tracking snippet in the
site. Every entity sends to the same host; the entity ID in the snippet picks the site.

## Update

```sh
$SVDIR/liwan/install.sh          # pinned version (default in the script)
$SVDIR/liwan/install.sh 1.10.0   # another release, without the "liwan-v" prefix
sv restart liwan
```

Find newer releases at https://github.com/explodingcamera/liwan/releases and bump the pinned default
in `install.sh` once it works. Back up `~/.local/share/liwan/data` before a version jump (a new
DuckDB storage format needs `liwan upgrade-duckdb`, which keeps the original as `.old`). Roll back by
installing the previous version and restoring the backup.

## Check

```sh
sv status liwan
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8088/    # 200
tail -n 30 $LOGDIR/sv/liwan/current
```
