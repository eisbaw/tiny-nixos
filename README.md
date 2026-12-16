# Tiny NixOS images

Boot-tested x86-64 VMs, hybrid ISOs and OCI containers, built from pure Nix, that measure what NixOS activation, systemd and a working Nix cost on disk. The smallest VM, [nix-tiny](nix-tiny/), is a 5.0 MiB image (5.05 MiB as a hybrid ISO, [iso-tiny](iso-tiny/); 3.65 MiB `.tar.xz` as an OCI container, [container-nix-tiny](container-nix-tiny/)) with a multi-user, sandboxed `nix-daemon`, DHCP networking and HTTPS substitution from cache.nixos.org.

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
nixos-real                373293056 bytes  356.000 MiB
nixos-real-initrdless     362807296 bytes  346.000 MiB
iso-baseline               95490048 bytes   91.066 MiB
iso-slim                   19513344 bytes   18.609 MiB
iso-nix                    22810624 bytes   21.754 MiB
iso-tiny                    5294080 bytes    5.049 MiB
container-nix-tiny          4777580 bytes    4.556 MiB
container-nixos-slim       58213539 bytes   55.517 MiB
$ nix develop -c just nix-tiny run    # serial console; Ctrl-A X quits
```

## Variants

![Image sizes of every variant next to the published minimal NixOS ISOs, log scale](sizes.svg)

### Boot-only images — all writable state lives in RAM

Booted, probed and discarded: a fixed system image with no persistence and no rebuild. The `-nix` siblings add a multi-user sandboxed `nix-daemon` over a tmpfs overlay of the projected store.

| Variant | MiB | PID 1 | NixOS activation | nix-daemon |
|---|---:|---|---|---|
| [systemd](systemd/) | 25.273 | systemd | Yes | No |
| [systemd-slim](systemd-slim/) | 18.832 | systemd | Yes | No |
| [busybox-activation](busybox-activation/) | 8.062 | BusyBox | Yes | No |
| [busybox-initramfs](busybox-initramfs/) | 4.000 | BusyBox | No | No |
| *External:* [siraben's smallest bootable NixOS ISO](https://gist.github.com/siraben/a8fce9912891d85e1ec3cf74081ba4f6) | 91 | systemd | Yes | No |
| [iso-baseline](iso-baseline/) (that ISO, rebuilt on this repo's pin) | 91.066 | systemd | Yes | No |
| [iso-slim](iso-slim/) (`systemd-slim` as a `-cdrom`-bootable hybrid ISO) | 18.609 | systemd | Yes | No |
| [iso-nix](iso-nix/) (`iso-slim` + static musl `nix-daemon`, `-cdrom` hybrid ISO) | 21.754 | systemd | Yes | Yes |
| [busybox-with-nix](busybox-with-nix/) | 31.605 | BusyBox | Yes | No |
| [systemd-nix](systemd-nix/) | 35.734 | systemd | Yes | Yes |
| [systemd-slim-nix](systemd-slim-nix/) | 29.289 | systemd | Yes | Yes |
| [busybox-activation-nix](busybox-activation-nix/) | 21.711 | BusyBox | Yes | Yes |
| [busybox-initramfs-nix](busybox-initramfs-nix/) | 18.871 | BusyBox | No | Yes |
| [nix-tiny](nix-tiny/) | 4.979 | BusyBox | No | Yes |
| [iso-tiny](iso-tiny/) (`nix-tiny` as a `-cdrom`-bootable hybrid ISO) | 5.049 | BusyBox | No | Yes |

The base images are tested with 32–128 MiB of RAM. The `-nix` siblings of the BusyBox variants are tested with 128 MiB, and the systemd ones with 256 MiB, because less RAM thrashes the compressed store.

The external ISO row is for comparison: an immutable xz-squashfs ISO that boots systemd with NixOS activation to a root shell, with no Nix, networking or `switch-to-configuration`. [iso-baseline](iso-baseline/) rebuilds it from the gist's `iso.nix` on this repo's pin and boots it from `-cdrom` in its check (95,490,048 bytes; its README lists the two 26.05 backports and the `command-not-found` fix). [iso-slim](iso-slim/) applies `systemd-slim`'s custom kernel and pruned store to the hybrid ISO format, dropping to **18.609 MiB** (4.9× smaller than the 91 MiB ISO). [iso-nix](iso-nix/) adds `nix-tiny`'s static LTO musl `nix-daemon` for +3.145 MiB (**21.754 MiB** total), and [iso-tiny](iso-tiny/) packages `nix-tiny` as a **5.049 MiB** hybrid ISO (+72 KiB over the raw MBR image). Most of the external ISO's closure trims (slim systemd and minimal util-linux overlays, dbus on the slim systemd without X11, empty hwdb, no lastlog, perlless `/etc`) are also used in [nixos-real](nixos-real/).

### OCI / Docker containers — no kernel, no initrd, no bootloader

Pure-userspace container images tested with `nix flake check` (OCI/docker-save format verification plus `unshare` execution probe) and rootless `podman`.

| Variant | `.tar.gz` MiB | `.tar.xz` MiB | Uncompressed `.tar` MiB |
|---|---:|---:|---:|
| [container-nix-tiny](container-nix-tiny/) | 4.556 | 3.652 | 10.410 |
| [container-nixos-slim](container-nixos-slim/) (perlless NixOS 26.05, glibc) | 55.517 | 30.450 | 161.338 |
| [container-nixos-slim](container-nixos-slim/) `--arg musl true` (glibc-free) | 37.951 | 19.926 | 113.037 |

### Rebuildable NixOS VMs — persistent ext4 root, generations, rollback

Real NixOS installations: `nix-shell`, sandboxed multi-user builds, `nixos-rebuild switch`, a system profile, a BIOS boot menu with generations and rollback. The `--arg musl true` candidates are glibc-free builds of the same folder.

| Variant | MiB |
|---|---:|
| [nixos-real](nixos-real/) | 356.000 |
| [nixos-real](nixos-real/) `--arg musl true` (glibc-free candidate) | 281.000 |
| [nixos-real-initrdless](nixos-real-initrdless/) | 346.000 |
| [nixos-real-initrdless](nixos-real-initrdless/) `--arg musl true` (glibc-free candidate) | 273.000 |
| [nixos-real-musl-dev](nixos-real-musl-dev/) (under validation) | — | — |

With opt-in `--arg ext4BlockSize 1024`, those four candidates drop a further 20–22 MiB raw (334.0 / 261.0 / 324.0 / 253.0 MiB) while passing the same offline 3-boot checks.

All verified images boot Linux 6.18.66 and the pinned NixOS 26.05 (`nixos-26.05.15577.02c2b5b48355`); the native-musl development variant is still under validation. The serial consoles grant root access. The BusyBox variants start their services through inittab.

[nix-tiny](nix-tiny/) (5,220,352 bytes) is the size-optimized nix-daemon image: static musl Nix built with LTO, section GC, mbedTLS and patches, a trimmed kernel with IPv4/TCP and virtio-net, a minimal BusyBox, and a 440-byte custom MBR loader. Its README has the step-by-step size history, from 19,787,776 bytes down to 5,220,352.

## A real, rebuildable NixOS VM

[nixos-real](nixos-real/) retains `nix-shell`, sandboxed builds, `nixos-rebuild`, a persistent system profile, a BIOS boot menu with generations and rollback. Its tested checkpoint is **373,293,056 bytes (356 MiB)** with a **205.7 MiB uncompressed closure** (215,673,280 bytes), or **350,224,384 bytes (334 MiB)** with opt-in `--arg ext4BlockSize 1024`. This is a raw writable ext4 VM disk, not an ISO or a projected/pruned store. The root is uncompressed; the initrd is xz-compressed and the kernel uses the normal `bzImage` boot format. Its size is therefore not directly comparable to the other variants' compressed squashfs images.

The offline check switches to a second generation, boots it, rolls back and boots generation 1 again. The five-boot online check also passes `nix-shell -p hello`, compiling a C program in that shell, rebuilding edited configuration and booting the locally built generation. Local development with a nixpkgs channel and compiler tools needs additional disk capacity; the README separates that measured cost from the installed system. An experimental glibc-free musl candidate (`--arg musl true`, **294,649,856 bytes / 281 MiB** raw, **158,654,832-byte** closure, or **261 MiB** with `ext4BlockSize 1024`; without `grep -P`) passes the offline checks and a glibc ELF audit of the closure; it is not the default. Full stripping and further reductions remain experimental and are tracked in `hyp`.

[nixos-real-initrdless](nixos-real-initrdless/) is the same real NixOS VM with one structural change: **there is no initrd**. The kernel (ext4, virtio-blk, devtmpfs mount all built in) mounts `/dev/vda1` directly, and NixOS's stock stage-2 activation mounts the persistent `/etc` overlay before systemd starts; the extlinux builder emits an `INITRD` line only for generations that have one. Tested at **362,807,296 bytes (346 MiB)** raw with a **206,232,688-byte closure** (opt-in 1 KiB ext4: **324 MiB**; glibc-free musl candidate: **286,261,248 bytes / 273 MiB** raw, **150,382,088-byte** closure, or **253 MiB** with 1 KiB ext4). It passes the offline 3-boot switch and rollback gates. The trade-off is documented in its README: with no stage-1 fsck, the ext4 journal is the only crash protection.

[nixos-real-musl-dev](nixos-real-musl-dev/) is a separate experimental native-musl development variant. It uses musl for both build and host platforms and a protected default `<nixpkgs>` import, so ordinary shells and their compiler/tool inputs must stay glibc-free. Its native SDK feasibility check passes; the new VM build/boot gates and disk measurements are pending. It does not change the existing variants.

## nix-daemon variants

The `-nix` images carry the pinned Nix 2.34.9, built without the S3/AWS store and with Boost built without ICU. Only the files the CLI and daemon load are projected into the image, which keeps the Nix layer at roughly 11–15 MiB on disk. The daemon runs as root with `sandbox = true`, `build-users-group = nixbld` and four build users, over a tmpfs overlay of the read-only store. Projected paths are registered with NAR hashes of their pruned contents, so `nix-store --verify --check-contents` passes. GC roots keep the system and Nix alive across `nix-collect-garbage`.

Each `-nix` check boots its image twice. The first boot runs the base variant's probe. In the second, the unprivileged `nobody` user builds a derivation through the daemon. That derivation fails if it is not sandboxed. The second boot then verifies store contents, collects garbage and rebuilds.

## Usage

```sh
nix develop                   # shell with just, QEMU and Python
just build                    # all images -> result/<variant>.{img,iso,tar.gz}
just sizes                    # byte and MiB size of each image
just check                    # nix flake check: boots VMs/ISOs under QEMU (TCG) and verifies containers
just <variant> run            # interactive serial console for one variant
```

Each variant folder's `justfile` is loaded as a module (`just <variant> build|size|check|run|clean`). Each also works standalone, either inside the folder (`just build`) or with plain `nix-build`. Flake outputs are `packages.x86_64-linux.<variant>` and `checks.x86_64-linux.<variant>`.

## Layout

The flake input and every `pin.nix` fetch the same nixexprs tarball, so flake builds and per-folder builds evaluate to identical derivations. Shared inputs (`pin.nix`, `kernel.nix`, `kernel.config`, `experiment.nix`, and for `-nix` folders `nix.nix`, `check-nix.py` and `source/{register,project-nix}.py`, `source/nix-{setup,probe,demo.nix}`) are copied into each folder so that each folder stays standalone. Keep the copies in sync when changing them. [nix-tiny](nix-tiny/) is the exception: it has its own `kernel.defconfig`, static `nix.nix`, MBR loader, init and `nix-setup`, and shares only `check-nix.py`, `source/register.py`, `source/nix-probe` and `source/nix-demo.nix`. `nixos-real`, `nixos-real-initrdless` and `nixos-real-musl-dev` instead use full NixOS closures and the standard disk-image builder, `iso-baseline` uses the full closure and the stock `iso-image.nix` builder, `iso-slim`/`iso-nix`/`iso-tiny` package the pruned/static variants as `-cdrom`-bootable hybrid ISOs, and `container-nix-tiny`/`container-nixos-slim` emit deterministic single-layer OCI/docker-save tarballs. The projected NixOS-based variants check that `experiment.nix` still evaluates to the toplevel in `toplevel.txt`, because their store projections and init scripts hard-code its store paths.

## Provenance

The five base images have the same byte sizes and partition layouts as the original boot-tested disks. Their contents differ in bytes because the kernel is compiled with the pinned gcc 15.3 and the timestamps differ. The `systemd` variant is a reconstruction: its original sources were lost, so it is built as `systemd-slim` without the four size-reduction steps. `busybox-with-nix` is the original single-user experiment, with Nix 2.28.3 from the official installer and no daemon or sandbox. It predates the nix-daemon requirement and is kept for comparison.

## References

- natkr, [NixOS but smol](https://natkr.com/2026-06-19-nixos-but-smol/): a stock minimal NixOS ISO from 458 MiB to 183 MiB.
- siraben, [Smallest bootable NixOS ISO](https://gist.github.com/siraben/a8fce9912891d85e1ec3cf74081ba4f6): continues that post from 183 MiB to 91 MiB.

## License

[MIT](LICENSE).
