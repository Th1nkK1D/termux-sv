# termux-sv

Termux services for my personal Android home lab.

An Android phone running [Termux](https://termux.dev) as a small always-on server. Services are
supervised by runit through [termux-services](https://wiki.termux.com/wiki/Termux-services); this repo
is the service directory itself (`$SVDIR` = `$PREFIX/var/service`), so a clone there is the live
setup. Only service definitions, build scripts and docs are tracked; programs, data and secrets
are not, and [`.bootstrap/`](.bootstrap) rebuilds the programs on a new device.

## Layout

| Where | What | In git |
|---|---|---|
| `$SVDIR/<svc>/run`, `log/run`, `down` | Service definitions | yes |
| `$SVDIR/.bootstrap/` | `install.sh`, per-service build/update scripts and docs | yes |
| `$PREFIX/opt/<svc>/` | Installed programs (rebuildable) | no |
| `~/repositories/<svc>/` | Source clones used by builds | no (own repos) |
| `~/.config/<svc>/` | Secrets and config | no, back up separately |
| `~/.local/share/<svc>/` | Data (databases) | no, back up separately |
| `$LOGDIR/sv/<svc>/current` | Logs (svlogd) | no |

Rule of thumb: everything under `$PREFIX` can be rebuilt; what is under `$HOME` must be backed up.
runsvdir only starts folders whose names don't begin with a dot, so `.bootstrap/`, `.git/` and the
top-level files are never started as services. Use `sv status */` (not `*`) to list only services.

## Services

| Service | Program | Port | Build / install | Secrets and data to restore |
|---|---|---|---|---|
| [bifrost](.bootstrap/bifrost/README.md) | `$PREFIX/opt/bifrost/bifrost-http` | 127.0.0.1:8080 | `.bootstrap/bifrost/build.sh` (from `~/repositories/bifrost`) | `~/.config/bifrost/setup_token`, `~/.local/share/bifrost/` |
| [caddy](.bootstrap/caddy/README.md) | `$PREFIX/opt/caddy/caddy` | Tailscale IP :443 | `.bootstrap/caddy/build.sh` | `~/.config/caddy/cloudflare_token` (certs re-issue by themselves) |
| [cloudflared](.bootstrap/packages/README.md) | `cloudflared` (pkg) | | `pkg install cloudflared` | `~/.cloudflared/token` |
| [goatcounter](.bootstrap/goatcounter/README.md) | `$PREFIX/opt/goatcounter/goatcounter` | 127.0.0.1:8088 | `.bootstrap/goatcounter/install.sh` | `~/.local/share/goatcounter/db.sqlite3` |
| [kerod](.bootstrap/kero/README.md) | `$PREFIX/opt/kero/kero` | none (SSH bridge) | `.bootstrap/kero/build.sh` (from `~/repositories/kero`) | `~/.config/kero/` (sessions; optional) |
| [nanobot](.bootstrap/nanobot/README.md) | `$PREFIX/opt/nanobot/venv` | 127.0.0.1:8765, :18790 | `.bootstrap/nanobot/install.sh` | `~/.nanobot/` (config with API key, workspace) |
| [peerpocket](.bootstrap/peerpocket/README.md) | `$PREFIX/opt/peerpocket/server.js` | 3000 | rsync the bundle from the build machine | `~/.local/share/peerpocket/usage.db` |
| [sshd](.bootstrap/packages/README.md) | `sshd` (pkg) | 8022 | `pkg install openssh` | `~/.ssh/`, `$PREFIX/etc/ssh/ssh_host_*` |
| [ssh-agent](.bootstrap/packages/README.md) | `ssh-agent` (pkg), down by default | | `pkg install openssh` | |

`~/.cloudflared` and `~/.nanobot` are the programs' own default locations, so they stay there.

## Network access

- **Public internet:** goatcounter and peerpocket, through the cloudflared tunnel.
- **Tailnet only:** bifrost, nanobot WebUI and Emby (an Android app, not a Termux service) at `https://<name>.ts.<domain>`, through Caddy ([details](.bootstrap/caddy/README.md)). bifrost and nanobot listen on localhost only.
- **All networks:** sshd 8022 (key login only; kept open as the way back in if Tailscale breaks).
- **Over SSH:** kerod, for Kero on other machines (`kero __bridge` through sshd).

## New device

```sh
pkg install git termux-services        # then restart Termux so service-daemon runs
cd $PREFIX/var/service
git init -b main && git remote add origin <url> && git fetch origin
git checkout -f -t origin/main         # $SVDIR is not empty, so clone would refuse
.bootstrap/install.sh                  # packages + builds; see its header
# restore secrets and data (table above). Tailscale: log the phone in with the Android app; if its
# Tailscale address changed, set the old one back in the admin console or update the *.ts DNS record.
sv restart bifrost caddy goatcounter kerod nanobot peerpocket cloudflared
sv status */
```

For Termux:Boot, `~/.termux/boot/startup` needs: `termux-wake-lock`, exports of `PREFIX`,
`SVDIR`, `LOGDIR`, then `service-daemon start`.

## After `pkg upgrade`

Packages that ship a service folder (`cloudflared`, `openssh` for sshd and ssh-agent) put their
default `down` file back when they are upgraded, which stops the service. Check after upgrading:

```sh
git -C $SVDIR status    # an unexpected "?? <svc>/down" means the service was stopped
sv-enable <svc>         # removes down and starts it
```

## Updating everything

The `update-services` skill (`.claude/skills/update-services/`) has an agent upgrade the packages
and every service, then verify they all run. It is generic: how to update and check each service is
in its `.bootstrap/<svc>/README.md`, so a new service only needs its own README.

## Adding a service

```sh
mkdir -p $SVDIR/foo/log
printf '#!/data/data/com.termux/files/usr/bin/sh\nexec $PREFIX/opt/foo/foo 2>&1\n' > $SVDIR/foo/run
chmod +x $SVDIR/foo/run
ln -s $PREFIX/share/termux-services/svlogger $SVDIR/foo/log/run
```

`run` must stay in the foreground. Start `run` scripts with
`PREFIX=${PREFIX:-/data/data/com.termux/files/usr}` when they use `$PREFIX`.

Also add `.bootstrap/foo/README.md` (and the build or install script, wired into `install.sh`) and
a row in the Services table. The README must have `## Update` (how to upgrade, pin and roll back,
or that it can't be done from the phone) and `## Check` (commands that prove it is healthy), because
the `update-services` skill relies on them. A service that only runs a Termux package goes into
`.bootstrap/packages/README.md` instead.

## Acknowledgements

This setup was built by running Claude Code directly on the phone, following
[claude-code-android](https://github.com/ferrumclaudepilgrim/claude-code-android), which covers
running Claude Code natively on Android through Termux (or AVF).

[auto-adb](https://github.com/Th1nkK1D/auto-adb), my own Android app that keeps ADB reachable over
the network without a cable, is also part of this setup.

## License

[MIT](LICENSE) © Withee Poositasai
