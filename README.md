# Tiny NixOS images

Boot-tested x86-64 disk images, built from pure Nix, that measure what NixOS activation, systemd and a working Nix cost on disk. The smallest, [nix-tiny](nix-tiny/), is a 5.0 MiB VM with a multi-user, sandboxed `nix-daemon`, DHCP networking and HTTPS substitution from cache.nixos.org.

Minimal Linux images usually drop Nix and the NixOS machinery first. These images keep them and price each piece in bytes. Each variant folder is self-contained, with its own nixpkgs pin, kernel configuration, sources, `default.nix` build and QEMU serial-console boot test. The repository stores no disk images, so every image is rebuilt from source.

## Quick start

Requires Nix with flakes on x86-64 Linux.

```console
$ nix develop -c just sizes
systemd                    26501120 bytes   25.273 MiB
systemd-slim               19746816 bytes   18.832 MiB
busybox-activation          8454144 bytes    8.062 MiB
busybox-initramfs           4194304 bytes    4.000 MiB
busybox-with-nix           33140736 bytes   31.605 MiB
systemd-nix                37470208 bytes   35.734 MiB
systemd-slim-nix           30711808 bytes   29.289 MiB
busybox-activation-nix     22765568 bytes   21.711 MiB
busybox-initramfs-nix      19787776 bytes   18.871 MiB
nix-tiny                    5220352 bytes    4.979 MiB
nixos-real                395313152 bytes  377.000 MiB
nixos-real-initrdless     382730240 bytes  365.000 MiB
$ nix develop -c just nix-tiny run    # serial console; Ctrl-A X quits
```

## Variants

| Variant | Disk bytes | MiB | PID 1 | NixOS activation | nix-daemon |
|---|---:|---:|---|---|---|
| [systemd](systemd/) | 26,501,120 | 25.273 | systemd | Yes | No |
| [systemd-slim](systemd-slim/) | 19,746,816 | 18.832 | systemd | Yes | No |
| [busybox-activation](busybox-activation/) | 8,454,144 | 8.062 | BusyBox | Yes | No |
| [busybox-initramfs](busybox-initramfs/) | 4,194,304 | 4.000 | BusyBox | No | No |
| [busybox-with-nix](busybox-with-nix/) | 33,140,736 | 31.605 | BusyBox | Yes | No |
| [systemd-nix](systemd-nix/) | 37,470,208 | 35.734 | systemd | Yes | Yes |
| [systemd-slim-nix](systemd-slim-nix/) | 30,711,808 | 29.289 | systemd | Yes | Yes |
| [busybox-activation-nix](busybox-activation-nix/) | 22,765,568 | 21.711 | BusyBox | Yes | Yes |
| [busybox-initramfs-nix](busybox-initramfs-nix/) | 19,787,776 | 18.871 | BusyBox | No | Yes |
| [nix-tiny](nix-tiny/) | 5,220,352 | 4.979 | BusyBox | No | Yes |
| [nixos-real](nixos-real/) | 395,313,152 | 377.000 | systemd | Yes | Yes |
| [nixos-real-initrdless](nixos-real-initrdless/) | 382,730,240 | 365.000 | systemd | Yes | Yes |
| [nixos-real-musl-dev](nixos-real-musl-dev/) (under validation) | Not yet measured | — | systemd | Yes | Yes |

The base images are tested with 32–128 MiB of RAM. The `-nix` siblings of the BusyBox variants are tested with 128 MiB, and the systemd ones with 256 MiB, because less RAM thrashes the compressed store.

The verified images boot Linux 6.18.66 and the pinned NixOS 26.05 (`nixos-26.05.15577.02c2b5b48355`); the new native-musl development variant is still under validation. The serial consoles grant root access. All writable state lives in RAM except in `nixos-real`, `nixos-real-initrdless` and `nixos-real-musl-dev`, which have persistent ext4 roots. The BusyBox variants start their services through inittab.

[nix-tiny](nix-tiny/) (5,220,352 bytes) is the size-optimized nix-daemon image: static musl Nix built with LTO, section GC, mbedTLS and patches, a trimmed kernel with IPv4/TCP and virtio-net, a minimal BusyBox, and a 440-byte custom MBR loader. Its README has the step-by-step size history, from 19,787,776 bytes down to 5,220,352.

## A real, rebuildable NixOS VM

[nixos-real](nixos-real/) retains `nix-shell`, sandboxed builds, `nixos-rebuild`, a persistent system profile, a BIOS boot menu with generations and rollback. Its tested checkpoint is **395,313,152 bytes (377 MiB)** with a **213.5 MiB uncompressed closure** (223,826,800 bytes). This is a raw writable ext4 VM disk, not an ISO or a projected/pruned store. The root is uncompressed; the initrd is xz-compressed and the kernel uses the normal `bzImage` boot format. Its size is therefore not directly comparable to the other variants' compressed squashfs images.

The offline check switches to a second generation, boots it, rolls back and boots generation 1 again. The five-boot online check also passes `nix-shell -p hello`, compiling a C program in that shell, rebuilding edited configuration and booting the locally built generation. Local development with a nixpkgs channel and compiler tools needs additional disk capacity; the README separates that measured cost from the installed system. An experimental glibc-free musl candidate (`--arg musl true`, 316,669,952 bytes raw, 166,925,312-byte closure; without `grep -P`) passes the same offline and online checks and a glibc ELF audit of the closure; it is not the default. Full stripping and further reductions remain experimental and are tracked in `hyp`.

[nixos-real-initrdless](nixos-real-initrdless/) is the same real NixOS VM with one structural change: **there is no initrd**. The kernel (ext4, virtio-blk, devtmpfs mount all built in) mounts `/dev/vda1` directly, and NixOS's stock stage-2 activation mounts the persistent `/etc` overlay before systemd starts; the extlinux builder emits an `INITRD` line only for generations that have one. Tested at **382,730,240 bytes (365 MiB)** raw with a **212,585,376-byte closure** (its glibc-free musl candidate: 306,184,192 raw, 156,879,776 closure). It passes the full offline and online gates, including switching, booting the locally rebuilt generation and rollback. The trade-off is documented in its README: with no stage-1 fsck, the ext4 journal is the only crash protection.

[nixos-real-musl-dev](nixos-real-musl-dev/) is a separate experimental native-musl development variant. It uses musl for both build and host platforms and a protected default `<nixpkgs>` import, so ordinary shells and their compiler/tool inputs must stay glibc-free. Its native SDK feasibility check passes; the new VM build/boot gates and disk measurements are pending. It does not change the existing variants.

## nix-daemon variants

The `-nix` images carry the pinned Nix 2.34.9, built without the S3/AWS store and with Boost built without ICU. Only the files the CLI and daemon load are projected into the image, which keeps the Nix layer at roughly 11–15 MiB on disk. The daemon runs as root with `sandbox = true`, `build-users-group = nixbld` and four build users, over a tmpfs overlay of the read-only store. Projected paths are registered with NAR hashes of their pruned contents, so `nix-store --verify --check-contents` passes. GC roots keep the system and Nix alive across `nix-collect-garbage`.

Each `-nix` check boots its image twice. The first boot runs the base variant's probe. In the second, the unprivileged `nobody` user builds a derivation through the daemon. That derivation fails if it is not sandboxed. The second boot then verifies store contents, collects garbage and rebuilds.

## nix-tiny size history

Disk bytes after each committed step of [nix-tiny](nix-tiny/); details, trade-offs and experiments that weren't kept are in its [README](nix-tiny/README.md). Each step passed `check.py` and `check-nix.py`; the networked steps also passed an HTTPS/substitution test against cache.nixos.org. The `hyp` column names the hypothesis record in [`hyp/`](hyp/) with the measured evidence (`hyp show H-…`).

| # | Change | Disk bytes | Δ bytes | hyp |
|---:|---|---:|---:|---|
| 0 | Start: copy of busybox-initramfs-nix (dynamic Nix 2.34.9 projection, ISO9660 + ISOLINUX) | 19,787,776 | | |
| 1 | Static musl Nix from `pkgsStatic`, `strip --strip-all`, `nuke-refs`; embedded sandbox shell replaces busybox-sandbox-shell | 15,241,216 | −4,546,560 | H-90bf138a |
| 2 | Trimmed kernel (savedefconfig, rounds 1–3: 2,909,184 → 1,745,920 B bzImage) | 14,192,640 | −1,048,576 | H-f417a09f |
| 3 | MBR + FAT12 + SYSLINUX instead of ISO9660 (no cylinder padding) | 13,764,096 | −428,544 | H-797192aa |
| 4 | BusyBox from allnoconfig with 75 applets (1,414,352 → 444,432 B) | 13,265,408 | −498,688 | H-8a6ff635 |
| 5 | Nix without AWS, meson `minsize`, `-ffunction-sections -fdata-sections`, `--gc-sections` | 10,054,144 | −3,211,264 | H-ae097ec1 |
| 6 | Kernel rounds 4–5 (EXPERT trims, printk off) | 9,917,952 | −136,192 | H-f417a09f |
| 7 | Dependency diet: curl without optional protocols/compressors, libarchive without XAR, no libcpuid | 9,419,264 | −498,688 | H-baeb2c5e |
| 8 | 440-byte custom MBR loader (`source/mbr.asm`) loads raw kernel + initrd sectors; no FAT/SYSLINUX | 9,158,144 | −261,120 | H-ccddd6c5 |
| 9 | All static C dependencies built with `-Os -ffunction-sections -fdata-sections` (section GC now reaches into them); curl without TLS | 7,491,072 | −1,667,072 | H-87d0e1d7 |
| 10 | No OpenSSL users besides Nix's own MD5/SHA (libgit2 without HTTPS/SSH, libarchive `--without-openssl`) | 6,143,488 | −1,347,584 | H-bb339919 |
| 11 | No embedded sandbox shell; system BusyBox mapped to `/bin/sh` in the sandbox | 6,036,992 | −106,496 | H-f774e342 |
| 12 | Kernel round 6 (no Intel MEI, perf PMU drivers, kernel crypto manager, …): bzImage 1,541,120 B | 5,967,360 | −69,632 | H-f417a09f |
| 13 | Nix patch: drop the Brotli sinks, so no libbrotli at all | 5,697,024 | −270,336 | H-1f98b8df |
| 14 | Minimal SQLite (no FTS/RTREE/JSON/…, extension loading off) | 5,500,416 | −196,608 | H-15672739 |
| 15 | Kernel without IPv4 (+ Nix sandbox patch), curl protocol trim | 5,258,752 | −241,664 | H-0cbcabcd |
| 16 | **Requirement change:** IPv4/TCP back in, virtio-net, DHCP, curl with OpenSSL TLS, CA bundle, default substituter; no-IPv4 patch reverted | 6,998,016 | +1,739,264 | |
| 17 | curl TLS via mbedTLS instead of OpenSSL (Nix xz 4,931,880 → 3,837,120 B) | 5,875,712 | −1,122,304 | H-9cf4c5e1 |
| 18 | mbedTLS trimmed to a TLS 1.2/1.3 client (no server, DTLS, PSK/DHE, legacy ciphers, rare curves, error strings) | 5,793,792 | −81,920 | H-f77d5af0 |
| 19 | nixpkgs hardening flags off for Nix and its C deps (stack protector, fortify3, zero-call-used-regs, PIC, ...) | 5,687,296 | −106,496 | H-3caad714 |
| 20 | No unwind tables in leaf C libraries that never call back into Nix (zstd, xz, zlib, openssl digests, mbedtls, …) | 5,666,816 | −20,480 | H-25ce91b3 |
| 21 | GCC LTO for the Nix components, meson pre-link replaced by `--whole-archive` (works around GCC `lto1` ICEs) | **5,220,352** | −446,464 | H-3241b065 |

Overall the image went from 19,787,776 to 5,220,352 bytes, 73.6% smaller.

## Usage

```sh
nix develop                   # shell with just, QEMU and Python
just build                    # all images -> result/<variant>.img
just sizes                    # byte and MiB size of each image
just check                    # nix flake check: boots every image under QEMU (TCG)
just <variant> run            # interactive serial console for one variant
```

Each variant folder's `justfile` is loaded as a module (`just <variant> build|size|check|run|clean`). Each also works standalone, either inside the folder (`just build`) or with plain `nix-build`. Flake outputs are `packages.x86_64-linux.<variant>` and `checks.x86_64-linux.<variant>`.

## Layout

The flake input and every `pin.nix` fetch the same nixexprs tarball, so flake builds and per-folder builds evaluate to identical derivations. Shared inputs (`pin.nix`, `kernel.nix`, `kernel.config`, `experiment.nix`, and for `-nix` folders `nix.nix`, `check-nix.py` and `source/{register,project-nix}.py`, `source/nix-{setup,probe,demo.nix}`) are copied into each folder so that each folder stays standalone. Keep the copies in sync when changing them. [nix-tiny](nix-tiny/) is the exception: it has its own `kernel.defconfig`, static `nix.nix`, MBR loader, init and `nix-setup`, and shares only `check-nix.py`, `source/register.py`, `source/nix-probe` and `source/nix-demo.nix`. `nixos-real`, `nixos-real-initrdless` and `nixos-real-musl-dev` instead use full NixOS closures and the standard disk-image builder. The projected NixOS-based variants check that `experiment.nix` still evaluates to the toplevel in `toplevel.txt`, because their store projections and init scripts hard-code its store paths.

## Provenance

The five base images have the same byte sizes and partition layouts as the original boot-tested disks. Their contents differ in bytes because the kernel is compiled with the pinned gcc 15.3 and the timestamps differ. The `systemd` variant is a reconstruction: its original sources were lost, so it is built as `systemd-slim` without the four size-reduction steps. `busybox-with-nix` is the original single-user experiment, with Nix 2.28.3 from the official installer and no daemon or sandbox. It predates the nix-daemon requirement and is kept for comparison.

## License

[MIT](LICENSE).
