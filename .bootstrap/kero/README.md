# kero (kerod)

[Kero](https://github.com/egoist/kero)'s session daemon, so Kero on other machines can run and
watch terminal sessions on the phone. Headless: no app here, only `kero` and `kerod`.

| Path | What |
|---|---|
| `$PREFIX/opt/kero/kero`, `libghostty-vt.so` | Server build, from `build.sh` |
| `$PREFIX/opt/kero/bin/kero` | Wrapper that unsets `LD_PRELOAD`, then runs `kero` (from `build.sh`) |
| `$PREFIX/opt/kero/shell/<shell>` | Login-shell wrapper, written by `run` on each start |
| `~/.local/bin/kero` | Link to the wrapper; Kero clients look for it here over SSH |
| `~/.config/kero/` | kerod's state, socket (`kerod.sock`) and `kerod.log` |
| `~/repositories/kero/` | Upstream clone used by `build.sh` |

## Connecting from another machine

Over SSH only. In Kero on the other machine, **Settings › Hosts**, add `<user>@<phone>:8022` (sshd,
key login). Kero runs `kero __bridge` here, which hands the connection to kerod. Nothing else
listens on the network.

Tailscale mode (`listen = tailnet://…`) doesn't work here: kerod asks the local tailscaled who is
connecting, and the Android Tailscale app's API isn't reachable from Termux.

## Why it's built here

- **glibc build.** Upstream's linux-arm64 server build expects `/lib/ld-linux-aarch64.so.1`, and
  kerod starts by re-running its own executable, which breaks under `grun`; `patchelf` can't edit
  Go binaries. `build.sh` builds it from source (pure Go) with `-ldflags -I` pointing at Termux's
  glibc loader (`glibc-runner` package), and fetches the pinned glibc `libghostty-vt.so`.
- **No `LD_PRELOAD` for kero.** termux-exec's preload is a bionic library that glibc programs
  can't load (`libc.so: invalid ELF header`). Termux terminals and SSH sessions set it, so
  `~/.local/bin/kero` is a wrapper that unsets it, and `run` unsets it for kerod.
- **Shell wrapper.** Kero starts every session, `kero new -- cmd` included, in the login shell, and
  can't find Termux's (`~/.termux/shell`) by itself. `run` writes `$PREFIX/opt/kero/shell/<name>`,
  which sets `LD_PRELOAD` for termux-exec (so `#!/usr/bin/env` scripts work) and starts the real
  shell as a login shell, and sets `SHELL` to it. The wrapper keeps the shell's name, so Kero
  still treats it as fish/bash.

## Update

```sh
$SVDIR/.bootstrap/kero/build.sh v2.1.37    # fetch that tag, build, install
sv restart kerod
```

Don't use `kero daemon update`: it installs upstream's build, which doesn't run here.

## Check

```sh
kero daemon status
kero new -n test -- claude --version && kero read test && kero close test
tail -f $LOGDIR/sv/kerod/current
```
