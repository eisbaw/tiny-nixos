# Tiny NixOS images

These x86-64 BIOS disk images explore how much disk NixOS activation, systemd and Nix cost. Each base variant has a `-nix` sibling that runs a multi-user, sandboxed `nix-daemon`. Each folder is self-contained. It holds its own nixpkgs pin, kernel configuration, sources, a pure Nix build (`default.nix`) and a QEMU serial-console boot test. The repository stores no disk images, so every image is rebuilt from source.

| Variant | Disk bytes | MiB | `-nix` sibling (nix-daemon) | MiB | PID 1 | NixOS activation |
|---|---:|---:|---|---:|---|---|
| [systemd](systemd/) | 26,501,120 | 25.273 | [systemd-nix](systemd-nix/) | 35.734 | systemd | Yes |
| [systemd-slim](systemd-slim/) | 19,746,816 | 18.832 | [systemd-slim-nix](systemd-slim-nix/) | 29.289 | systemd | Yes |
| [busybox-activation](busybox-activation/) | 8,454,144 | 8.062 | [busybox-activation-nix](busybox-activation-nix/) | 21.711 | BusyBox | Yes |
| [busybox-initramfs](busybox-initramfs/) | 4,194,304 | 4.000 | [busybox-initramfs-nix](busybox-initramfs-nix/) | 18.871 | BusyBox | No |
| [busybox-with-nix](busybox-with-nix/) | 33,140,736 | 31.605 | — | | BusyBox | Yes |
| — | | | [nix-tiny](nix-tiny/) | 5.424 | BusyBox | No |

The base images are tested with 32–128 MiB of RAM. The `-nix` siblings of the BusyBox variants are tested with 128 MiB, and the systemd ones with 256 MiB, because less RAM thrashes the compressed store.

The five base images have the same byte sizes and partition layouts as the original boot-tested disks. Their contents differ in bytes because the kernel is compiled with the pinned gcc 15.3 and the timestamps differ. The `systemd` variant is a reconstruction: its original sources were lost, so it is built as `systemd-slim` without the four size-reduction steps. `busybox-with-nix` is the original single-user experiment, with Nix 2.28.3 from the official installer and no daemon or sandbox. It predates the nix-daemon requirement and is kept for comparison.

All images boot Linux 6.18.66 and the pinned NixOS 26.05 (`nixos-26.05.15577.02c2b5b48355`). The serial consoles grant root access, and all writable state lives in RAM. The BusyBox variants start their services through inittab.

[nix-tiny](nix-tiny/) (5,687,296 bytes) is the size-optimized nix-daemon image: static musl Nix built with section GC, mbedTLS and patches, a trimmed kernel with IPv4/TCP and virtio-net, a minimal BusyBox, and a 440-byte custom MBR loader. Its README has the step-by-step size history, from 19,787,776 bytes down to 5,687,296.

## nix-daemon variants

The `-nix` images carry the pinned Nix 2.34.9, built without the S3/AWS store and with Boost built without ICU. Only the files the CLI and daemon load are projected into the image, which keeps the Nix layer at roughly 11–15 MiB on disk. The daemon runs as root with `sandbox = true`, `build-users-group = nixbld` and four build users, over a tmpfs overlay of the read-only store. Projected paths are registered with NAR hashes of their pruned contents, so `nix-store --verify --check-contents` passes. GC roots keep the system and Nix alive across `nix-collect-garbage`.

Each `-nix` check boots its image twice. The first boot runs the base variant's probe. In the second, the unprivileged `nobody` user builds a derivation through the daemon. That derivation fails if it is not sandboxed. The second boot then verifies store contents, collects garbage and rebuilds.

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

The flake input and every `pin.nix` fetch the same nixexprs tarball, so flake builds and per-folder builds evaluate to identical derivations. Shared inputs (`pin.nix`, `kernel.nix`, `kernel.config`, `experiment.nix`, and for `-nix` folders `nix.nix`, `check-nix.py` and `source/{register,project-nix}.py`, `source/nix-{setup,probe,demo.nix}`) are copied into each folder so that each folder stays standalone. Keep the copies in sync when changing them. The NixOS-based variants check that `experiment.nix` still evaluates to the toplevel in `toplevel.txt`, because their store projections and init scripts hard-code its store paths.
