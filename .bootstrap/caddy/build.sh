#!/data/data/com.termux/files/usr/bin/bash
# Build Caddy with the Cloudflare DNS module (for the *.ts.<domain> certificate) and install it
# as $PREFIX/opt/caddy/caddy.
#   build.sh              pinned Caddy version below
#   build.sh v2.11.0      another version
# DEST=/some/path build.sh   installs elsewhere (to test without replacing the live binary).
# Restart afterwards: sv restart caddy
set -eu
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
CADDY_VERSION=${1:-v2.11.9}
DEST=${DEST:-$PREFIX/opt/caddy/caddy}

dpkg -s golang >/dev/null 2>&1 || pkg install -y golang
GOBIN="$HOME/go/bin" go install github.com/caddyserver/xcaddy/cmd/xcaddy@latest
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
"$HOME/go/bin/xcaddy" build "$CADDY_VERSION" \
  --with github.com/caddy-dns/cloudflare \
  --output "$tmp/caddy"
mkdir -p "$(dirname "$DEST")"
cp "$tmp/caddy" "$DEST.new"
mv -f "$DEST.new" "$DEST"      # rename: safe while the old binary is running
"$DEST" version
"$DEST" list-modules | grep -q '^dns.providers.cloudflare$' && echo "cloudflare module: ok"
