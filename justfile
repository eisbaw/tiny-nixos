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

variants := "systemd systemd-slim busybox-activation busybox-initramfs busybox-with-nix systemd-nix systemd-slim-nix busybox-activation-nix busybox-initramfs-nix nix-tiny nixos-real nixos-real-initrdless nixos-real-musl-dev iso-baseline"

# List recipes, including every variant module.
default:
    @just --list --list-submodules

# Build all images into ./result/<variant>.img (disk images) or ./result/<variant>.iso (ISOs).
[group('build')]
build:
    nix build .#default

# Print the size of every image. Each variant has exactly one result/<variant>.{img,iso}.
[group('build')]
sizes: build
    @for v in {{variants}}; do f=$(ls result/$v.img result/$v.iso 2>/dev/null) \
      && [ "$(echo "$f" | wc -l)" = 1 ] && stat -L -c "%s $v" "$f" || { echo "no single image for $v" >&2; exit 1; }; done \
      | awk '{ printf "%-24s %10d bytes %8.3f MiB\n", $2, $1, $1 / 1048576 }'

# Remove ./result symlinks here and in every variant folder.
[group('build')]
clean:
    rm -f result */result

# Boot every image under QEMU and run its probe (nix flake check).
[group('test')]
check:
    nix flake check -L
