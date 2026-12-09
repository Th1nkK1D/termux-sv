# cloudflared

Cloudflare tunnel that exposes goatcounter and peerpocket to the internet. Runs the `cloudflared`
package; the token is in `~/.cloudflared/token`. The only tracked files here are the service
definitions.

## Update

```sh
pkg update && pkg upgrade
```

An upgrade wipes this folder: the package's `prerm` runs `rm -rf $PREFIX/var/service/cloudflared`,
then the new package unpacks its stock `run`, `down` and `log/run`. After an upgrade
`git -C $SVDIR status` shows ` M cloudflared/run` (the `--protocol http2` flag is gone),
` D cloudflared/README.md` and `?? cloudflared/down`; untracked files in the folder are lost.
Restore the tracked files, then remove `down` and start it:

```sh
cd $SVDIR
git restore cloudflared/run cloudflared/README.md
sv-enable cloudflared
```

Restart only if the package was upgraded and the files were already restored: `sv restart cloudflared`.

## Check

```sh
sv status cloudflared
cloudflared --version
tail -n 20 $LOGDIR/sv/cloudflared/current   # "Registered tunnel connection ... protocol=http2" lines
git -C $SVDIR status --short cloudflared     # empty: run still has --protocol http2
```
