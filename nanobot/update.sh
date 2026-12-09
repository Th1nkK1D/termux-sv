#!/data/data/com.termux/files/usr/bin/bash
# Update nanobot in this venv and re-apply the Termux patches it needs.
#
#   ./update.sh            upgrade to the latest release
#   ./update.sh 0.4.1      install a specific version (also works as a rollback)
#   ./update.sh --patch-only   only apply the Termux patches (used by install.sh)
#
# Steps: backup -> stop service -> pip upgrade -> patches -> pip check ->
# start service -> health check. If the service is not healthy afterwards,
# the previous version is reinstalled and started again.
#
# The shebang points at bash directly because Termux has no /usr/bin/env.

set -eu

DIR=$(cd "$(dirname "$0")" && pwd)       # holds patches/
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
export SVDIR=${SVDIR:-$PREFIX/var/service}
VENV=${NANOBOT_VENV:-$PREFIX/opt/nanobot/venv}
STATE="$HOME/.local/share/nanobot"     # backups/ and update.log
PY="$VENV/bin/python"
PIP="$VENV/bin/pip"
NANOBOT="$VENV/bin/nanobot"
SERVICE=nanobot
HEALTH_URL=http://127.0.0.1:18790/health
LOG="$STATE/update.log"
KEEP_BACKUPS=5
GUARD_FAILED=0
THINKING_FAILED=0

target=${1:-}

say() { printf '==> %s\n' "$*"; }
version() { "$PIP" show nanobot-ai 2>/dev/null | sed -n 's/^Version: //p'; }

# --- Patches ---------------------------------------------------------------
# Each patch checks whether it is needed and fixes it if so. Add new ones here
# and call them from apply_patches.

# Some prebuilt Android wheels have extensions that are not linked to
# libpython, so importing them fails with "cannot locate symbol Py..." and the
# gateway/WebUI cannot start. Rebuild the installed version from source, linked
# against libpython. --no-cache-dir is required: pip otherwise reuses the cached
# bad wheel.
#   watchfiles: always ships such a wheel.
#   cryptography: normally Termux's python-cryptography (system site-packages),
#     but when that version breaks a pin (pyOpenSSL caps it), pip installs the
#     Android wheel into the venv.
rebuild_against_libpython() {
  local dist=$1 module=$2 ver pyver
  if "$PY" -c "import $module" 2>/dev/null; then
    return 0
  fi
  ver=$("$PIP" show "$dist" 2>/dev/null | sed -n 's/^Version: //p')
  [ -n "$ver" ] || return 0
  say "patch: rebuilding $dist $ver against libpython"
  pyver=$("$PY" -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
  RUSTFLAGS="-C link-arg=-L$PREFIX/lib -C link-arg=-lpython$pyver" \
    "$PIP" install --force-reinstall --no-deps --no-cache-dir \
    --no-binary "$dist" "$dist==$ver"
  "$PY" -c "import $module" || { echo "$dist still fails to import" >&2; return 1; }
}

# nanobot only runs tools.exec.denyPatterns when restrictToWorkspace is on.
# patches/exec_guard.py makes the guard always run. If upstream changed the
# code it refuses to patch. That must not abort an update (service is down,
# set -e), so it only warns, loudly.
patch_exec_guard() {
  if ! "$PY" "$DIR/patches/exec_guard.py"; then
    say "WARNING: exec guard patch failed; denyPatterns are NOT enforced"
    GUARD_FAILED=1
  fi
}

# Signed thinking blocks replayed to Anthropic cause 400s once the tools list
# changes; patches/anthropic_thinking.py stops replaying them. Warn-only, same
# reasoning as patch_exec_guard.
patch_anthropic_thinking() {
  if ! "$PY" "$DIR/patches/anthropic_thinking.py"; then
    say "WARNING: anthropic thinking patch failed; Anthropic 400 errors may return"
    THINKING_FAILED=1
  fi
}

apply_patches() {
  rebuild_against_libpython watchfiles watchfiles
  rebuild_against_libpython cryptography cryptography.hazmat.bindings._rust
  patch_exec_guard
  patch_anthropic_thinking
}

# --- Helpers ---------------------------------------------------------------

backup() {
  mkdir -p "$STATE/backups"
  chmod 700 "$STATE" "$STATE/backups"
  file="$STATE/backups/nanobot-data-$(date +%Y%m%d-%H%M%S)-v${old}.tar.gz"
  # ~/.nanobot holds config.json (API key, WebUI password): keep it private.
  # Logs are excluded; they are large and not worth restoring.
  (umask 077 && tar czf "$file" -C "$HOME" --exclude='.nanobot/logs' .nanobot)
  say "backup: $file"
  # shellcheck disable=SC2012
  ls -1t "$STATE"/backups/nanobot-data-*.tar.gz | tail -n +$((KEEP_BACKUPS + 1)) | xargs -r rm -f
}

healthy() {
  i=0
  while [ "$i" -lt 60 ]; do
    if curl -fs "$HEALTH_URL" 2>/dev/null | grep -q '"ready": true'; then
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done
  return 1
}

# --- Main ------------------------------------------------------------------

[ -x "$PY" ] || { echo "venv not found at $VENV (run install.sh)" >&2; exit 1; }

if [ "$target" = "--patch-only" ]; then
  apply_patches
  exit 0
fi

mkdir -p "$STATE"

exec > >(tee -a "$LOG") 2>&1
say "$(date '+%F %T') update started"

old=$(version)
say "current version: $old"

backup

have_service=0
if [ -d "$SVDIR/$SERVICE" ] && sv status "$SERVICE" >/dev/null 2>&1; then
  have_service=1
  say "stopping service"
  sv down "$SERVICE" >/dev/null
  sleep 2
fi

if [ -n "$target" ]; then
  say "installing nanobot-ai==$target"
  "$PIP" install -q "nanobot-ai==$target"
else
  say "upgrading nanobot-ai"
  "$PIP" install -q --upgrade nanobot-ai
fi

apply_patches
"$PIP" check
new=$(version)
say "installed version: $new"

if [ "$have_service" = 1 ]; then
  say "starting service"
  sv up "$SERVICE" >/dev/null
  if healthy; then
    say "healthy"
  else
    echo "service did not become healthy after update" >&2
    if [ "$new" != "$old" ]; then
      say "rolling back to $old"
      sv down "$SERVICE" >/dev/null || true
      "$PIP" install -q "nanobot-ai==$old"
      apply_patches
      sv up "$SERVICE" >/dev/null
      if healthy; then
        say "rolled back to $old and healthy; the failed update's logs are in $PREFIX/var/log/sv/$SERVICE/current"
      else
        echo "still unhealthy after rollback; check: tail $PREFIX/var/log/sv/$SERVICE/current" >&2
      fi
    fi
    exit 1
  fi
fi

[ "$GUARD_FAILED" = 1 ] && say "WARNING: exec guard patch is NOT active, see patches/exec_guard.py"
[ "$THINKING_FAILED" = 1 ] && say "WARNING: anthropic thinking patch is NOT active, see patches/anthropic_thinking.py"

if [ "$old" = "$new" ]; then
  say "done: already on $new"
else
  say "done: $old -> $new"
fi
"$NANOBOT" --version
