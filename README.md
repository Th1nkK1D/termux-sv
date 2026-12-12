# termux-sv

Termux services for my personal Android home lab.

An Android phone running [Termux](https://termux.dev) as a small always-on server. Services are
supervised by runit through [termux-services](https://wiki.termux.com/wiki/Termux-services); this repo
is the service directory itself (`$SVDIR` = `$PREFIX/var/service`), so a clone there is the live
setup. Only service definitions, build scripts and docs are tracked; programs, data and secrets
are not, and [`install.sh`](install.sh) rebuilds the programs on a new device.

## Layout

| Where | What | In git |
|---|---|---|
| `$SVDIR/<svc>/run`, `log/run`, `down` | Service definitions | yes |
| `$SVDIR/<svc>/README.md`, `build.sh`, `install.sh`, `update.sh` | Per-service docs and build/update scripts | yes |
| `$SVDIR/install.sh` | Installs and builds everything on a new device | yes |
| `$PREFIX/opt/<svc>/` | Installed programs (rebuildable) | no |
| `~/repositories/<svc>/` | Source clones used by builds | no (own repos) |
| `~/.config/<svc>/` | Secrets and config | no, back up separately |
| `~/.local/share/<svc>/` | Data (databases) | no, back up separately |
| `$LOGDIR/sv/<svc>/current` | Logs (svlogd) | no |

Rule of thumb: everything under `$PREFIX` can be rebuilt; what is under `$HOME` must be backed up.
runsvdir only starts folders whose names don't begin with a dot, so `.git/`, `.claude/` and the
top-level files are never started as services. Use `sv status */` (not `*`) to list only services.

## Services

| Service | Program | Port | Build / install | Secrets and data to restore |
|---|---|---|---|---|
| [bifrost](bifrost/) | `$PREFIX/opt/bifrost/bifrost-http` | 127.0.0.1:8080 | `bifrost/build.sh` (from `~/repositories/bifrost`) | `~/.config/bifrost/setup_token`, `~/.local/share/bifrost/` |
| [caddy](caddy/) | `$PREFIX/opt/caddy/caddy` | Tailscale IP :443 | `caddy/build.sh` | `~/.config/caddy/cloudflare_token` (certs re-issue by themselves) |
| [cloudflared](cloudflared/) | `cloudflared` (pkg) | | `pkg install cloudflared` | `~/.cloudflared/token` |
| [goatcounter](goatcounter/) | `$PREFIX/opt/goatcounter/goatcounter` | 127.0.0.1:8088 | `goatcounter/install.sh` | `~/.local/share/goatcounter/db.sqlite3` |
| [kerod](kerod/) | `$PREFIX/opt/kero/kero` | none (SSH bridge) | `kerod/build.sh` (from `~/repositories/kero`) | `~/.config/kero/` (sessions; optional) |
| [nanobot](nanobot/) | `$PREFIX/opt/nanobot/venv` | 127.0.0.1:8765, :18790 | `nanobot/install.sh` | `~/.nanobot/` (config with API key, workspace) |
| [peerpocket](peerpocket/) | `$PREFIX/opt/peerpocket/server.js` | 3000 | rsync the bundle from the build machine | `~/.local/share/peerpocket/usage.db` |
| [sshd](sshd/) | `sshd` (pkg) | 8022 | `pkg install openssh` | `~/.ssh/`, `$PREFIX/etc/ssh/ssh_host_*` |
| [ssh-agent](ssh-agent/) | `ssh-agent` (pkg), down by default | | `pkg install openssh` | |
| [wakapi](wakapi/) | `$PREFIX/opt/wakapi/wakapi` | 127.0.0.1:3333 | `wakapi/install.sh` | `~/.config/wakapi/env`, `~/.local/share/wakapi/wakapi_db.db` |

`~/.cloudflared` and `~/.nanobot` are the programs' own default locations, so they stay there.

## Network access

- **Public internet:** goatcounter and peerpocket, through the cloudflared tunnel.
- **Tailnet only:** bifrost, nanobot WebUI, wakapi and Emby (an Android app, not a Termux service) at `https://<name>.ts.<domain>`, through Caddy ([details](caddy/)). bifrost, nanobot and wakapi listen on localhost only.
- **All networks:** sshd 8022 (key login only; kept open as the way back in if Tailscale breaks).
- **Over SSH:** kerod, for Kero on other machines (`kero __bridge` through sshd).

## New device

```sh
pkg install git termux-services        # then restart Termux so service-daemon runs
cd $PREFIX/var/service
git init -b main && git remote add origin <url> && git fetch origin
git checkout -f -t origin/main         # $SVDIR is not empty, so clone would refuse
./install.sh                           # packages + builds; see its header
# restore secrets and data (table above). Tailscale: log the phone in with the Android app; if its
# Tailscale address changed, set the old one back in the admin console or update the *.ts DNS record.
sv restart bifrost caddy goatcounter kerod nanobot peerpocket wakapi cloudflared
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

The `cloudflared` package also deletes its whole folder on upgrade (the tracked `README.md` and the
customized `run` included) and unpacks stock files; restore them with `git restore` before
`sv-enable` (see [cloudflared](cloudflared/README.md#update)). openssh only overwrites its stock
`run` files, which match the tracked ones.

## Updating everything

The `update-services` skill (`.claude/skills/update-services/`) has an agent upgrade the packages
and every service, then verify they all run. It is generic: how to update and check each service is
in its `<svc>/README.md`, so a new service only needs its own README.

## Adding a service

```sh
mkdir -p $SVDIR/foo/log
printf '#!/data/data/com.termux/files/usr/bin/sh\nexec $PREFIX/opt/foo/foo 2>&1\n' > $SVDIR/foo/run
chmod +x $SVDIR/foo/run
ln -s $PREFIX/share/termux-services/svlogger $SVDIR/foo/log/run
```

`run` must stay in the foreground. Start `run` scripts with
`PREFIX=${PREFIX:-/data/data/com.termux/files/usr}` when they use `$PREFIX`.

Also add `foo/README.md` (and a build or install script next to it, wired into the top-level
`install.sh`) and
a row in the Services table. The README must have `## Update` (how to upgrade, pin and roll back,
or that it can't be done from the phone) and `## Check` (commands that prove it is healthy), because
the `update-services` skill relies on them. A service that only runs a Termux package needs just the README.
Don't add folders without a `run` file (runsvdir would try to start them), and don't reuse runit's
names in a service folder for anything else: `run`, `finish`, `check`, `down`, `control/`, `log/`,
`supervise/`.

## Acknowledgements

This setup was built by running Claude Code directly on the phone, following
[claude-code-android](https://github.com/ferrumclaudepilgrim/claude-code-android), which covers
running Claude Code natively on Android through Termux (or AVF).

[auto-adb](https://github.com/Th1nkK1D/auto-adb), my own Android app that keeps ADB reachable over
the network without a cable, is also part of this setup.

## License

[MIT](LICENSE) © Withee Poositasai
