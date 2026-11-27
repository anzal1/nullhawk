#!/bin/sh
# install.sh: bootstrap Nullhawk after you clone it. Local only: no network, no sudo,
# nothing outside this folder. Safe to run again, it never overwrites your files.

set -u
ROOT=$(cd "$(dirname "$0")" && pwd)
cd "$ROOT" || exit 1

fail=0
need() {
  if command -v "$1" >/dev/null 2>&1; then echo "ok      $1 found"
  else echo "MISSING $1: $2" >&2; fail=1; fi
}

echo "Checking tools"
need git "install git from your package manager"
need python3 "install Python 3.8 or newer"
if command -v python3 >/dev/null 2>&1; then
  python3 -I -c 'import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)' \
    || { echo "MISSING python3 3.8 or newer (found $(python3 -V 2>&1))" >&2; fail=1; }
fi
[ "$fail" -eq 0 ] || { echo "Fix the above and run ./install.sh again." >&2; exit 1; }

echo
echo "Setting up files"
chmod +x scripts/*.sh scripts/*.py bin/nullhawk install.sh 2>/dev/null
echo "chmod   scripts/*, bin/nullhawk"

copy_if_missing() {
  if [ -f "$2" ]; then echo "keep    $2 (already exists)"
  elif [ -f "$1" ]; then cp "$1" "$2" && echo "create  $2"
  else echo "MISSING $1, cannot create $2" >&2; fail=1; fi
}
copy_if_missing registry/models.example.yml registry/models.yml
copy_if_missing templates/scope.example.yml scope.yml
[ "$fail" -eq 0 ] || exit 1

cat <<'DONE'

You are set up. Next:

  1. Add your models: edit registry/models.yml, then export the key each model names
     in auth_env (for example: export MY_KEY=...). Keys stay in your shell, not in files.
  2. Declare scope: edit scope.yml with only targets you are authorized to test.
  3. Check the wiring:   bin/nullhawk doctor
     No keys or VM yet?  bin/nullhawk doctor --offline --no-sandbox
  4. Run a lane:         bin/nullhawk hunt recon "Map app.example.com" --target app.example.com

Optional: put bin/nullhawk on your PATH with
  ln -s "$PWD/bin/nullhawk" ~/.local/bin/nullhawk
DONE
