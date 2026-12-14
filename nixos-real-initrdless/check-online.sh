#!/usr/bin/env bash
# The networked test runs outside the Nix build sandbox. Use only a disposable writable disk.
# NIXOS_REAL_MUSL=true tests the experimental musl target (default.nix's musl argument) in
# every build below; unset or false tests the default glibc image.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
musl=${NIXOS_REAL_MUSL:-false}
case $musl in true|false) ;; *) echo "NIXOS_REAL_MUSL must be true or false, not '$musl'" >&2; exit 2;; esac
build=(nix-build --arg musl "$musl" --no-out-link)
disk=$(mktemp --suffix=.img)
trap 'rm -f "$disk"' EXIT
cp --sparse=always "$("${build[@]}")" "$disk"
chmod u+w "$disk"
cache=$("${build[@]}" -A cache)
gen1=$("${build[@]}" -A gen1.config.system.build.toplevel)
gen2=$("${build[@]}" -A gen2.config.system.build.toplevel)
export QEMU="$(nix-build --no-out-link -E '(import (import ./pin.nix) {}).qemu_test')/bin/qemu-system-x86_64"
python3 check.py "$disk" "$cache" --gen1 "$gen1" --gen2 "$gen2" --memory 2048 --online
