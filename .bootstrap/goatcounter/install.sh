#!/data/data/com.termux/files/usr/bin/bash
# Build GoatCounter with Termux's Go and install it as $PREFIX/opt/goatcounter/goatcounter.
#   install.sh            pinned version below
#   install.sh v2.8.0     another release
# DEST=/some/path install.sh   installs elsewhere (to test without replacing the live binary).
# Restart afterwards: sv restart goatcounter
set -eu
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
VERSION=${1:-v2.7.0}
DEST=${DEST:-$PREFIX/opt/goatcounter/goatcounter}

dpkg -s golang >/dev/null 2>&1 || pkg install -y golang
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
GOBIN="$tmp" go install "zgo.at/goatcounter/v2/cmd/goatcounter@$VERSION"
mkdir -p "$(dirname "$DEST")"
cp "$tmp/goatcounter" "$DEST.new"
mv -f "$DEST.new" "$DEST"      # rename: safe while the old binary is running
"$DEST" version
