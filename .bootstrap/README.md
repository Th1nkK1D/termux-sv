# Termux services

runit service definitions for termux-services (`$SVDIR` = `$PREFIX/var/service`), kept in git so
they can be restored on a new device. Only definitions and build scripts are tracked; programs,
data and secrets are not.

## Layout

| Where | What | In git |
|---|---|---|
| `$SVDIR/<svc>/run`, `log/run`, `down` | Service definitions | yes |
| `$SVDIR/.bootstrap/` | This README, `install.sh`, per-service build/update scripts | yes |
| `$PREFIX/opt/<svc>/` | Installed programs (rebuildable) | no |
| `~/repositories/<svc>/` | Source clones used by builds | no (own repos) |
| `~/.config/<svc>/` | Secrets and config | no, back up separately |
| `~/.local/share/<svc>/` | Data (databases) | no, back up separately |
| `$LOGDIR/sv/<svc>/current` | Logs (svlogd) | no |

Rule of thumb: everything under `$PREFIX` can be rebuilt; what is under `$HOME` must be backed up.
runsvdir ignores dot-folders, so `.bootstrap/` and `.git/` are never started as services.

## Services

| Service | Program | Port | Build / install | Secrets and data to restore |
|---|---|---|---|---|
| bifrost | `$PREFIX/opt/bifrost/bifrost-http` | 127.0.0.1:8080 | `bifrost/build.sh` (from `~/repositories/bifrost`) | `~/.config/bifrost/setup_token`, `~/.local/share/bifrost/` |
| caddy | `$PREFIX/opt/caddy/caddy` | Tailscale IP :443 | `caddy/build.sh` | `~/.config/caddy/cloudflare_token` (certs re-issue by themselves) |
| cloudflared | `cloudflared` (pkg) | | `pkg install cloudflared` | `~/.cloudflared/token` |
| goatcounter | `$PREFIX/opt/goatcounter/goatcounter` | 127.0.0.1:8088 | `goatcounter/install.sh` | `~/.local/share/goatcounter/db.sqlite3` |
| nanobot | `$PREFIX/opt/nanobot/venv` | 127.0.0.1:8765, :18790 | `nanobot/install.sh` | `~/.nanobot/` (config with API key, workspace) |
| peerpocket | `$PREFIX/opt/peerpocket/server.js` | 3000 | copy bundle, see `peerpocket/README.md` | `~/.local/share/peerpocket/usage.db` |
| sshd | `sshd` (pkg) | 8022 | `pkg install openssh` | `~/.ssh/`, `$PREFIX/etc/ssh/ssh_host_*` |
| ssh-agent | `ssh-agent` (pkg), down by default | | `pkg install openssh` | |

`~/.cloudflared` and `~/.nanobot` are the programs' own default locations, so they stay there.

## Network access

- **Public internet:** goatcounter and peerpocket, through the cloudflared tunnel.
- **Tailnet only:** bifrost, nanobot WebUI and Emby at `https://<name>.ts.<domain>`, through Caddy (`caddy/README.md`). bifrost and nanobot listen on localhost only.
- **All networks:** sshd 8022 (key login only; kept open as the way back in if Tailscale breaks).

## New device

```sh
pkg install git termux-services        # then restart Termux so service-daemon runs
cd $PREFIX/var/service
git init -b main && git remote add origin <url> && git fetch origin
git checkout -f -t origin/main         # $SVDIR is not empty, so clone would refuse
.bootstrap/install.sh                  # packages + builds; see its header
# restore secrets and data (table above). Tailscale: log the phone in with the Android app; if its
# Tailscale address changed, set the old one back in the admin console or update the *.ts DNS record.
sv restart bifrost caddy goatcounter nanobot peerpocket cloudflared
sv status *
```

For Termux:Boot, `~/.termux/boot/startup` needs: `termux-wake-lock`, exports of `PREFIX`,
`SVDIR`, `LOGDIR`, then `service-daemon start`.

## Adding a service

```sh
mkdir -p $SVDIR/foo/log
printf '#!/data/data/com.termux/files/usr/bin/sh\nexec $PREFIX/opt/foo/foo 2>&1\n' > $SVDIR/foo/run
chmod +x $SVDIR/foo/run
ln -s $PREFIX/share/termux-services/svlogger $SVDIR/foo/log/run
```

`run` must stay in the foreground. Start `run` scripts with
`PREFIX=${PREFIX:-/data/data/com.termux/files/usr}` when they use `$PREFIX`.
