#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
: "${PREFIX:?Run this in Termux}"
chmod 700 "$ROOT/xxq"
if [ -e "$PREFIX/bin/xxq" ] || [ -L "$PREFIX/bin/xxq" ]; then
  [ "$(realpath "$PREFIX/bin/xxq")" = "$ROOT/xxq" ] || { echo "Existing xxq command; refusing overwrite."; exit 1; }
else
  ln -s "$ROOT/xxq" "$PREFIX/bin/xxq"
fi
echo "xxQ command installed. Run xxq setup."
