#!/usr/bin/env bash
# The networked test runs outside the Nix build sandbox. Use only a disposable writable disk.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
disk=$(mktemp --suffix=.img)
trap 'rm -f "$disk"' EXIT
cp --sparse=always "$(nix-build --no-out-link)" "$disk"
chmod u+w "$disk"
cache=$(nix-build -A cache --no-out-link)
gen1=$(nix-build -A gen1.config.system.build.toplevel --no-out-link)
gen2=$(nix-build -A gen2.config.system.build.toplevel --no-out-link)
export QEMU="$(nix-build --no-out-link -E '(import (import ./pin.nix) {}).qemu_test')/bin/qemu-system-x86_64"
python3 check.py "$disk" "$cache" --gen1 "$gen1" --gen2 "$gen2" --memory 2048 --online
