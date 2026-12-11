#!/usr/bin/env bash
# Six boots on a disposable disk: cold native-musl SDK provisioning, source build,
# local rebuild, new-generation boot, rollback and original-generation boot.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
disk=$(mktemp --suffix=.img)
trap 'rm -f "$disk"' EXIT
cp --sparse=always "$(nix-build --no-out-link)" "$disk"
chmod u+w "$disk"
cache=$(nix-build -A cache --no-out-link)
gen1=$(nix-build -A gen1.config.system.build.toplevel --no-out-link)
gen2=$(nix-build -A gen2.config.system.build.toplevel --no-out-link)
python=$(nix-build -A gen1.pkgs.python3Minimal --no-out-link)/bin/python3
readelf=$(nix-build -A native.binutils --no-out-link)/bin/readelf
export QEMU="$(nix-build --no-out-link -E '(import (import ./pin.nix) {}).qemu_test')/bin/qemu-system-x86_64"
python3 check.py "$disk" "$cache" --gen1 "$gen1" --gen2 "$gen2" --python "$python" \
  --readelf "$readelf" --memory 2048 --extra-gib "${NIXOS_MUSL_DEV_EXTRA_GIB:-8}" --online
