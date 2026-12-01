#!/data/data/com.termux/files/usr/bin/bash
# Build Bifrost (UI + Go binary) natively on Termux and install it as $PREFIX/opt/bifrost/bifrost-http.
# Usage: build.sh [--pull]   (--pull: git pull the clone first; clones it if missing)
# DEST=/some/path build.sh   installs elsewhere, e.g. to test a build without replacing the live one.
set -euo pipefail

PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
REPO="$HOME/repositories/bifrost"
DEST=${DEST:-$PREFIX/opt/bifrost/bifrost-http}

[ -d "$REPO" ] || git clone https://github.com/maximhq/bifrost "$REPO"
cd "$REPO"
[ "${1:-}" = "--pull" ] && git pull --ff-only

# 1. UI. Call vite via node: its shebang (/usr/bin/env) doesn't exist on Termux.
echo "==> Building UI"
(cd ui && { [ -d node_modules ] || npm ci --ignore-scripts; } \
  && node node_modules/vite/bin/vite.js build)
rm -rf transports/bifrost-http/ui
cp -r ui/out transports/bifrost-http/ui

# 2. Local go.work: dev branch needs unreleased sibling modules (make can't run here).
echo "==> Setting up go.work"
rm -f go.work go.work.sum
go work init ./cli ./core ./framework ./transports
for d in ./plugins/*/; do [ -f "$d/go.mod" ] && go work use "$d"; done

# 3. Go binary. -checklinkname=0 works around wlynxg/anet's net.zoneCache linkname on Android.
echo "==> Building bifrost-http"
mkdir -p tmp "$(dirname "$DEST")"
VERSION="v$(tr -d '[:space:]' < transports/version)"
(cd transports && CGO_ENABLED=1 go build -ldflags="-w -s -checklinkname=0 -X main.Version=$VERSION" -o ../tmp/bifrost-http ./bifrost-http)

# 4. Install atomically (rename works even while the old binary is running).
cp tmp/bifrost-http "$DEST.new"
mv -f "$DEST.new" "$DEST"
echo "==> Installed $DEST (restart bifrost to use it)"
