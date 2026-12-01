# cloudflared

Cloudflare tunnel that exposes goatcounter and peerpocket to the internet. Runs the `cloudflared`
package; the token is in `~/.cloudflared/token`. The only tracked files here are the service
definitions.

## Update

```sh
pkg update && pkg upgrade
```

An upgrade puts the package's default `down` file back, which stops the service. Check
`git -C $SVDIR status`, and run `sv-enable cloudflared` for an unexpected `?? cloudflared/down`.
Restart only if the package was upgraded: `sv restart cloudflared`.

## Check

```sh
sv status cloudflared
cloudflared --version
tail -n 20 $LOGDIR/sv/cloudflared/current   # "Registered tunnel connection" lines
```
