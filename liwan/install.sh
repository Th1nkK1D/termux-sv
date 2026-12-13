#!/data/data/com.termux/files/usr/bin/bash
# Install a Liwan release (prebuilt static musl arm64 binary) as $PREFIX/opt/liwan/liwan.
#   install.sh            pinned version below
#   install.sh 1.9.0      another release (without the "liwan-v" prefix)
# DEST=/some/path install.sh   installs elsewhere (to test without replacing the live binary).
# Restart afterwards: sv restart liwan
set -eu
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
VERSION=${1:-1.9.0}
DEST=${DEST:-$PREFIX/opt/liwan/liwan}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://github.com/explodingcamera/liwan/releases/download/liwan-v$VERSION/liwan-aarch64-unknown-linux-musl.tar.gz" | tar xz -C "$tmp"
mkdir -p "$(dirname "$DEST")"
cp "$tmp/liwan" "$DEST.new"
mv -f "$DEST.new" "$DEST"      # rename: safe while the old binary is running
"$DEST" --help | head -n 1
