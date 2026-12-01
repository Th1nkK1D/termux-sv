# Package services: cloudflared, sshd, ssh-agent

These services run programs from Termux packages, so they have no build script. Their `run` files
are the only thing tracked here.

## Update

```sh
pkg update && pkg upgrade
```

An upgrade puts the package's default `down` file back, which stops the service. Check
`git -C $SVDIR status`, and run `sv-enable <svc>` for an unexpected `?? <svc>/down`.
`ssh-agent` is meant to stay down (its `down` file is tracked).

Restart a service only if its package was upgraded. For `sshd`, validate first with `sshd -t`:
restarting keeps current sessions, but a broken config locks you out of new ones, and it is the way
back in if Tailscale breaks.

## Check

```sh
sv status cloudflared sshd ssh-agent       # cloudflared and sshd up, ssh-agent down
tail -n 20 $LOGDIR/sv/cloudflared/current  # "Registered tunnel connection" lines
sshd -t                                    # config valid
tail -n 20 $LOGDIR/sv/sshd/current
```
