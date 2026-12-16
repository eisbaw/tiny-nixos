# Tiny NixOS images. Run recipes inside `nix develop`, which provides just and QEMU.
# Each variant folder's justfile is a module: `just systemd-slim build`, `just busybox-with-nix check`, ...

mod systemd
mod systemd-slim
mod busybox-activation
mod busybox-initramfs
mod busybox-with-nix
mod systemd-nix
mod systemd-slim-nix
mod busybox-activation-nix
mod busybox-initramfs-nix
mod nix-tiny
mod nixos-real
mod nixos-real-initrdless
mod nixos-real-musl-dev
mod iso-baseline
mod iso-slim
mod iso-nix
mod iso-tiny
mod container-nix-tiny
mod container-nixos-slim

variants := "systemd systemd-slim busybox-activation busybox-initramfs busybox-with-nix systemd-nix systemd-slim-nix busybox-activation-nix busybox-initramfs-nix nix-tiny nixos-real nixos-real-initrdless nixos-real-musl-dev iso-baseline iso-slim iso-nix iso-tiny container-nix-tiny container-nixos-slim"

# List recipes, including every variant module.
default:
    @just --list --list-submodules

# Build all images into ./result/<variant>.{img,iso,tar.gz}.
[group('build')]
build:
    nix build .#default

# Print the size of every image. Each variant has exactly one result/<variant>.{img,iso,tar.gz}.
[group('build')]
sizes: build
    @for v in {{variants}}; do n=0; for e in img iso tar.gz; do [ -e "result/$v.$e" ] && f="result/$v.$e" && n=$((n + 1)); done; \
      [ "$n" = 1 ] || { echo "sizes: expected exactly one result/$v.{img,iso,tar.gz}, found $n" >&2; exit 1; }; \
      bytes=$(stat -L -c %s "$f") || exit 1; \
      awk -v v="$v" -v b="$bytes" 'BEGIN { printf "%-24s %10d bytes %8.3f MiB\n", v, b, b / 1048576 }'; done

# Remove ./result symlinks here and in every variant folder.
[group('build')]
clean:
    rm -f result */result

# Boot every image under QEMU and run its probe (nix flake check).
[group('test')]
check:
    nix flake check -L
