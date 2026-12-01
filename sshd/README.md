# sshd and ssh-agent

Both come from the `openssh` package. sshd listens on 8022 (key login only) and is the way back in
if Tailscale breaks. `ssh-agent` is down by default and should stay down (its `down` file is
tracked). Only the service definitions are tracked here.

## Update

```sh
pkg update && pkg upgrade
```

An upgrade puts the package's default `down` file back, which stops the service. Check
`git -C $SVDIR status`, and run `sv-enable sshd` for an unexpected `?? sshd/down`. Never
`sv-enable ssh-agent`.

Restart only if the package was upgraded, and validate first with `sshd -t`: restarting keeps
current sessions, but a broken config locks you out of new ones.

## Check

```sh
sv status sshd ssh-agent       # sshd up, ssh-agent down
sshd -t                        # config valid
tail -n 20 $LOGDIR/sv/sshd/current
```
