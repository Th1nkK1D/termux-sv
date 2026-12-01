# caddy: HTTPS over Tailscale

Gives tailnet devices HTTPS names (`<name>.ts.<domain>`; the real domain is in
[`caddy/Caddyfile`](../../caddy/Caddyfile)) for services on the phone, while those services listen on
localhost only. Not reachable from Wi-Fi or mobile networks.

| Name | Goes to |
|---|---|
| `https://bifrost.ts.<domain>` | `127.0.0.1:8080` |
| `https://nanobot.ts.<domain>` | `127.0.0.1:8765` |
| `https://emby.ts.<domain>` | `127.0.0.1:8096` (Emby app) |

## How it fits together

- **Tailscale** is the Android app. The phone's tailnet address (`100.x.y.z`) stays the same
  unless the phone is removed from the tailnet and added again; it can be set back by hand in the
  admin console (Machines → Edit machine IPv4).
- **DNS** (Cloudflare, zone `<domain>`): `A  *.ts  <phone's Tailscale address>`, **DNS only** (grey cloud).
- **Certificate**: one wildcard `*.ts.<domain>` from Let's Encrypt via the Cloudflare DNS
  challenge, renewed by Caddy. Stored in `~/.local/share/caddy/`.
- **Token**: `~/.config/caddy/cloudflare_token` (mode 600, not in git). Custom token with
  `Zone · Zone · Read` and `Zone · DNS · Edit` on `<domain>` only.
- **`$SVDIR/caddy/run`** finds the `100.x` address with `ifconfig`, waits for it at boot, and
  restarts Caddy when it changes (then update the DNS record). Caddy binds only that address,
  ports 443 and 80 (80 redirects to HTTPS). Admin API is off; edit `Caddyfile`, then
  `sv restart caddy`.
- Caddy sets `X-Forwarded-For`, so bifrost logs the real tailnet client.

## Adding a name

Add a `@name host name.ts.<domain>` / `handle` block to `$SVDIR/caddy/Caddyfile` and
`sv restart caddy`. The wildcard DNS record and certificate already cover it.

## Build

`build.sh` installs `xcaddy` and builds Caddy with `github.com/caddy-dns/cloudflare` into
`$PREFIX/opt/caddy/caddy` (Termux's package has no DNS modules).

## Troubleshooting

- `no Tailscale address yet` in the log: the Tailscale app is off or not connected.
- A name doesn't resolve on some Wi-Fi: the router blocks DNS answers pointing to private
  addresses (rebinding protection). Use another DNS server on that device, e.g. 1.1.1.1.
- Logs: `tail -f $LOGDIR/sv/caddy/current`.
