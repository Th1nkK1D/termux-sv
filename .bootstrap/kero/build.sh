#!/data/data/com.termux/files/usr/bin/bash
# Build the Kero server (kero + kerod) for Termux and install it in $PREFIX/opt/kero.
# The release's linux-arm64 build expects /lib/ld-linux-aarch64.so.1, so it is rebuilt here with
# Termux's glibc loader as its interpreter (Go's -I). Kero is pure Go (CGO_ENABLED=0); it loads the
# glibc libghostty-vt.so beside it, downloaded as upstream's scripts/build-server.sh does.
#   build.sh            build the current checkout
#   build.sh v2.1.37    fetch and check out that tag first (clones if missing)
# DEST=/some/dir build.sh   installs elsewhere. Restart afterwards: sv restart kerod
set -eu
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
REPO="$HOME/repositories/kero"
DEST=${DEST:-$PREFIX/opt/kero}
LOADER="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"

for p in golang glibc-runner; do dpkg -s "$p" >/dev/null 2>&1 || pkg install -y "$p"; done
[ -d "$REPO" ] || git clone https://github.com/egoist/kero "$REPO"
cd "$REPO"
if [ -n "${1:-}" ]; then
  git fetch --depth 1 origin tag "$1"
  git -c advice.detachedHead=false checkout "$1"
fi

version=$(python3 -c 'import json; print(json.load(open("mygo.json"))["version"])')
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "==> Building kero $version"
CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -trimpath \
  -ldflags "-s -w -I $LOADER -X main.version=$version -X github.com/egoist/mygo.production=1" \
  -o "$tmp/kero" ./cmd/kero-server

echo "==> Fetching libghostty-vt"
go mod download github.com/egoist/mygo
manifest="$(go list -m -f '{{.Dir}}' github.com/egoist/mygo)/plugins/terminal/mygo-plugin.json"
read -r url sha < <(python3 -c '
import json, sys
for lib in json.load(open(sys.argv[1]))["libraries"]:
    if lib["name"] == "libghostty-vt":
        f = lib["files"]["linux-arm64"]; print(f["url"], f["sha256"])' "$manifest")
curl -fsSL "$url" -o "$tmp/libghostty-vt.so"
echo "$sha  $tmp/libghostty-vt.so" | sha256sum -c - >/dev/null

mkdir -p "$DEST"
for f in kero libghostty-vt.so; do
  cp "$tmp/$f" "$DEST/$f.new"
  mv -f "$DEST/$f.new" "$DEST/$f"    # rename: safe while kerod runs
done

# What ~/.local/bin/kero links to: Termux terminals and SSH sessions set termux-exec's
# LD_PRELOAD, which this glibc binary can't load.
mkdir -p "$DEST/bin"
cat > "$DEST/bin/kero" <<WRAP
#!$PREFIX/bin/sh
unset LD_PRELOAD
exec $DEST/kero "\$@"
WRAP
chmod 700 "$DEST/bin/kero"
"$DEST/kero" --version
