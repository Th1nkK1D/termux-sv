#!/data/data/com.termux/files/usr/bin/bash
# Create the nanobot venv at $PREFIX/opt/nanobot/venv and apply the Termux patches.
#   install.sh             pinned versions from requirements.lock (reproduces the known-good set)
#   install.sh --latest    latest nanobot-ai, ignoring the lock
# Does not touch the service; restart it afterwards (sv restart nanobot).
# Regenerate the lock after an update: $PREFIX/opt/nanobot/venv/bin/pip freeze --local > requirements.lock
set -eu
DIR=$(cd "$(dirname "$0")" && pwd)
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
VENV=${NANOBOT_VENV:-$PREFIX/opt/nanobot/venv}

# Only install what is missing: `pkg install` would also upgrade packages (python itself) that are present.
deps="python rust binutils perl libxml2 libxslt libjpeg-turbo python-cryptography python-pillow"
missing=$(for p in $deps; do dpkg -s "$p" >/dev/null 2>&1 || echo "$p"; done)
[ -z "$missing" ] || pkg install -y $missing

if [ -e "$VENV" ]; then echo "$VENV already exists; remove it first to rebuild" >&2; exit 1; fi
mkdir -p "$(dirname "$VENV")"
python -m venv --system-site-packages "$VENV"
"$VENV/bin/pip" install -q --upgrade pip
if [ "${1:-}" = "--latest" ]; then
  "$VENV/bin/pip" install nanobot-ai
else
  "$VENV/bin/pip" install -r "$DIR/requirements.lock"   # every pinned package, extras included
fi
NANOBOT_VENV="$VENV" "$DIR/update.sh" --patch-only
"$VENV/bin/pip" check
"$VENV/bin/nanobot" --version
[ -d "$HOME/.nanobot" ] || echo "No ~/.nanobot yet: run $VENV/bin/nanobot onboard, then set the provider key"
