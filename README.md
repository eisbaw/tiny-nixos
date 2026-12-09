# Tiny NixOS images

Five x86-64 BIOS disk images explore how much disk NixOS activation, systemd and an on-device Nix package manager cost. Each folder is self-contained. It holds its own nixpkgs pin, kernel configuration, sources, a pure Nix build (`default.nix`) and a QEMU serial-console boot test (`check.py`). The repository stores no disk images, so every image is rebuilt from source.

| Variant | Disk bytes | MiB | PID 1 | NixOS activation | Nix in guest | Test RAM |
|---|---:|---:|---|---|---|---:|
| [systemd](systemd/) | 26,501,120 | 25.273 | systemd | Yes | No | 128 MiB |
| [systemd-slim](systemd-slim/) | 19,746,816 | 18.832 | systemd | Yes | No | 128 MiB |
| [busybox-activation](busybox-activation/) | 8,454,144 | 8.062 | BusyBox | Yes | No | 64 MiB |
| [busybox-initramfs](busybox-initramfs/) | 4,194,304 | 4.000 | BusyBox | No | No | 32 MiB |
| [busybox-with-nix](busybox-with-nix/) | 33,140,736 | 31.605 | BusyBox | Yes | 2.28.3 | 128 MiB |

All five rebuilt images have the same byte sizes and partition layouts as the original boot-tested disks. Their contents differ in bytes because the kernel is compiled with the pinned gcc 15.3 and the timestamps differ. The `systemd` variant is a reconstruction: its original sources were lost, so it is built as `systemd-slim` without the four size-reduction steps.

All images boot Linux 6.18.66 and the pinned NixOS 26.05 (`nixos-26.05.15577.02c2b5b48355`). The serial consoles grant root access, and all writable state lives in RAM. The BusyBox variants start their services through inittab. The Nix-equipped variant builds a local derivation offline and installs it in a temporary profile. Its single-user builds run with sandboxing disabled.

## Usage

Requires Nix with flakes on x86-64 Linux.

```sh
nix develop                   # shell with just, QEMU and Python
just build                    # all images -> result/<variant>.img
just sizes                    # byte and MiB size of each image
just check                    # nix flake check: boots every image under QEMU (TCG)
just systemd-slim run         # interactive serial console for one variant
```

Each variant folder's `justfile` is loaded as a module (`just <variant> build|size|check|run|clean`). Each also works standalone, either inside the folder (`just build`) or with plain `nix-build`. Flake outputs are `packages.x86_64-linux.<variant>` and `checks.x86_64-linux.<variant>`.

## Layout

The flake input and every `pin.nix` fetch the same nixexprs tarball, so flake builds and per-folder builds evaluate to identical derivations. Shared inputs (`pin.nix`, `kernel.nix`, `kernel.config`, `experiment.nix`) are copied into each folder so that each folder stays standalone. Keep the copies in sync when changing them. The NixOS-based variants check that `experiment.nix` still evaluates to the toplevel in `toplevel.txt`, because their store projections and init scripts hard-code its store paths.
