# goatcounter

[GoatCounter](https://www.goatcounter.com) web analytics, built with Termux's Go, behind the
cloudflared tunnel (plain HTTP on loopback only).

| Path | What |
|---|---|
| `$PREFIX/opt/goatcounter/goatcounter` | The built binary |
| `.bootstrap/goatcounter/install.sh` | Builds a release with `go install` and installs the binary |
| `~/.local/share/goatcounter/db.sqlite3` | Data (SQLite). Back it up; `-automigrate` upgrades the schema on start |

Listens on `127.0.0.1:8088`.

## Update

```sh
$SVDIR/.bootstrap/goatcounter/install.sh            # pinned version (default in the script)
$SVDIR/.bootstrap/goatcounter/install.sh v2.8.0     # another release
sv restart goatcounter
```

Find newer tags at https://github.com/arp242/goatcounter/releases and bump the pinned default in
`install.sh` once it works. Back up `db.sqlite3` before a version jump (`-automigrate` changes the schema on start). Roll back by installing the previous tag and restoring the backup.

## Check

```sh
sv status goatcounter
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8088/    # 303 (redirect to the site)
tail -n 30 $LOGDIR/sv/goatcounter/current
```
