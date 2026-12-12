#!/data/data/com.termux/files/usr/bin/bash
# Install everything the services need on a fresh device. Safe to re-run: existing builds are kept
# (nanobot refuses to overwrite its venv; bifrost, goatcounter and wakapi are rebuilt in place).
#   install.sh                 all
#   install.sh bifrost nanobot  only these
set -eu
DIR=$(cd "$(dirname "$0")" && pwd)
want=${*:-pkgs bifrost caddy goatcounter kerod nanobot peerpocket wakapi}
has() { case " $want " in *" $1 "*) return 0;; esac; return 1; }

if has pkgs; then
  pkg install -y cloudflared openssh nodejs golang clang git glibc-runner
fi
if has bifrost; then "$DIR/bifrost/build.sh"; fi
if has caddy; then "$DIR/caddy/build.sh"; fi
if has goatcounter; then "$DIR/goatcounter/install.sh"; fi
if has wakapi; then "$DIR/wakapi/install.sh"; fi
if has kerod; then "$DIR/kerod/build.sh"; mkdir -p ~/.local/bin; ln -sfn "${PREFIX:-/data/data/com.termux/files/usr}/opt/kero/bin/kero" ~/.local/bin/kero; fi
if has nanobot; then
  if [ -e "${PREFIX:-/data/data/com.termux/files/usr}/opt/nanobot/venv" ]; then echo "nanobot venv exists, skipping"
  else "$DIR/nanobot/install.sh"; fi
fi
if has peerpocket; then echo "peerpocket: copy the bundle by hand, see $DIR/peerpocket/README.md"; fi
mkdir -p ~/.config ~/.local/share
echo "Done. Restore secrets and data (see $DIR/README.md), then restart the services."
