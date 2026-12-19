#!/data/data/com.termux/files/usr/bin/bash
# Build Wakapi with Termux's Go (pure Go, no CGO) and install it as $PREFIX/opt/wakapi/wakapi.
#   install.sh           pinned version below
#   install.sh 2.19.0    another release tag
# DEST=/some/path install.sh   installs elsewhere (to test without replacing the live binary).
# Restart afterwards: sv restart wakapi
set -eu
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
VERSION=${1:-2.19.1}
DEST=${DEST:-$PREFIX/opt/wakapi/wakapi}

dpkg -s golang >/dev/null 2>&1 || pkg install -y golang
dpkg -s git >/dev/null 2>&1 || pkg install -y git
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone -q --depth 1 --branch "$VERSION" https://github.com/muety/wakapi.git "$tmp/src"
(cd "$tmp/src" && CGO_ENABLED=0 go build -o "$tmp/wakapi" .)
mkdir -p "$(dirname "$DEST")"
cp "$tmp/wakapi" "$DEST.new"
mv -f "$DEST.new" "$DEST"      # rename: safe while the old binary is running
echo "installed wakapi $VERSION to $DEST"
