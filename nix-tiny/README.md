# nix-tiny: smallest image with a working nix-daemon

An x86-64 BIOS disk image that boots BusyBox init with a multi-user, sandboxed `nix-daemon`, IPv4/TCP networking (DHCP over virtio-net) and HTTPS access to binary caches. The disk is **5,220,352 bytes (4.98 MiB)**. It started as a copy of [busybox-initramfs-nix](../busybox-initramfs-nix/) at 19,787,776 bytes. Every step below was measured and boot-tested. The hypotheses, falsification criteria and evidence are recorded in [`../hyp/`](../hyp/) (`hyp status`, `hyp show H-…`), and the work items are tracked in Backlog.md as TASK-15.\* and TASK-16.\* (LTO).

## What still works

- `nix-daemon` runs as root with `sandbox = true` and `build-users-group = nixbld`, plus four build users. The sandbox shell is the system BusyBox (`sandbox-paths = /bin/sh=/bin/busybox`).
- An unprivileged user builds through the daemon. The store database is registered from NAR hashes of the shipped contents, so `nix-store --verify --check-contents` and `nix-collect-garbage` pass.
- Networking uses DHCP on `eth0` (BusyBox `udhcpc`) and writes `/etc/resolv.conf`. HTTPS goes through curl + mbedTLS, with the CA bundle in the store (`ssl-cert-file`). The default substituter is `https://cache.nixos.org`, with signature checking.
- Tested with 128 MiB of RAM in the checks. The offline daemon probe also passed at 48 MiB, under KVM, in the no-IPv4 build at 5,258,752 B; the networked image hasn't been re-measured.

## What was given up

| Removed | Consequence |
|---|---|
| AWS S3 store, libcpuid, Brotli (patch `source/nix-no-brotli.patch`) | No `s3://` stores; `.nar.br` caches and `compression=br` fail with an explicit error; no CPU micro-architecture detection |
| curl protocols other than http(s)/file, HTTP/2 and HTTP/3, IDN, PSL, NTLM, Kerberos | Plain HTTP/1.1 over TLS only |
| libgit2 HTTPS/SSH | libgit2 is used for local repositories and the tarball cache; Nix fetches git remotes with the `git` CLI, which isn't in the image anyway |
| SQLite extras (FTS, RTREE, JSON, …) | None for Nix's database |
| Kernel printk | No kernel messages at all, not even panics |
| Compiler hardening (stack protector, fortify3, stack-clash protection, zero-call-used-regs, PIC, relro) in Nix and its libraries | Fewer exploit mitigations in the root `nix-daemon`; about 96 KB xz saved |
| Kernel extras (IPv6, BPF, kallsyms, cgroups, perf PMU drivers, ACPI extras, …) | VM-only kernel for QEMU `pc`: virtio-blk, virtio-net and a serial console |
| SYSLINUX | `source/mbr.asm` needs a BIOS with INT 13h extensions and INT 15h E801/87h (SeaBIOS has both) |

## Size history

Disk bytes after each committed step. Each step passed `check.py` and `check-nix.py`; the networked steps also passed an HTTPS/substitution test against cache.nixos.org.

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
| 21 | GCC LTO for the Nix components, with meson's pre-link replaced by `--whole-archive` (Nix 11,767,688 → 9,896,424 B stripped) | **5,220,352** | −446,464 | H-3241b065 |

Overall the image went from 19,787,776 to 5,220,352 bytes, 73.6% smaller.

## Tried and not kept

| Experiment | Result |
|---|---|
| curl without TLS alone (step 9 attribution) | Only 29,900 B of xz saved: libgit2 still linked libssl (falsified, H-c34bfa49) |
| Clang 21 LTO for the Nix components (`compiler = "clang"`) | Works (lld, llvm-ar, an empty `libgcc_eh.a` stub) and passes all probes, but the image is 5,634,048 B: GCC LTO is 413 KB smaller (H-6b08a300) |
| GCC 16.2 LTO (`compiler = "gcc16"`) | Works with the same pre-link workaround, but the image is 5,244,928 B (24 KB larger than GCC 15.3), and the static toolchain isn't in the binary cache |
| lld `--icf=all` (identical code folding) | 2.1% smaller uncompressed but 28 KB **larger** after xz (falsified, H-71297cfb) |
| Kernel round 10 (SLUB_TINY, no AMD/other CPU support, firmware loader, legacy syscalls) | Identical vmlinux: the options were already off or forced on (H-68427f09) |
| Removing 25 more BusyBox applets/features (find, sort, ping, history, tab completion, …) | 13 KB xz; not worth the poorer shell (H-5fbb6613) |
| `tinyconfig` + an explicit fragment instead of trimming the old config | 1,995,776 B bzImage, larger than the trimmed 1,541,120 B |
| Kernel without ACPI | 147 KB smaller, but the VM can't power off ("Power off not available") |
| Stronger xz settings for the kernel | The kernel's own `xz_wrap.sh` settings were already the smallest |
| Whole-file xz (16 MiB dictionary) for the Nix binary instead of 1 MiB squashfs blocks | About 190 KB smaller, but Nix would have to be unpacked into RAM at boot (+12 MiB that can't be evicted); not adopted |

## LTO and GCC's pre-link crash

Nix's meson build pre-links each library with `g++ -r` so that static-initializer registrations (primops, commands, store types) survive static linking. With LTO, that `-r` step is GCC's incremental LTO link (`-flinker-output=rel`), and it fails on GCC 15.3 and 16.2 alike:

- With `-ffat-lto-objects`, `lto1` segfaults in `modref_tree<int>::merge` during IPA inlining. A two-file reduction (nix-util's `unix/signals.cc` and `url.cc`) shows the trigger is `-ffat-lto-objects` on the `-r` link itself, whether or not the inputs are fat, and `-fno-ipa-modref` doesn't avoid it. It matches the open [GCC PR 101625](https://gcc.gnu.org/bugzilla/show_bug.cgi?id=101625).
- Without it, nix-expr's pre-link ICEs in `add_symbol_to_partition_1` (`lto-partition.cc`).
- Pre-linking with `-fno-lto -fno-use-linker-plugin` keeps the IR but fails at the final link: slim objects leave the archive index empty (undefined references), and fat ones give `multiple prevailing defs for '__ct_base '`.

`nix.nix` therefore turns the pre-link off for GCC LTO (`prelink : false`) and links the seven Nix libraries `--whole-archive` at the final link, which keeps every registration (same 116 builtins, identical `--help`, 20 store types). GCC 16.2 also needs `#include <sys/syscall.h>` in `unix/file-descriptor.cc`, which GCC 15's libstdc++ pulled in through `bits/atomic_wait.h`; `nix.nix` adds it for `compiler = "gcc16"`.

## Where it stops

The returns have flattened. The last experiments, in order:

| Experiment | Change in image size |
|---|---:|
| mbedTLS client-only config (step 18) | −81,920 B |
| Hardening flags off (step 19) | −106,496 B |
| No unwind tables in leaf C libraries (step 20) | −20,480 B |
| Kernel round 10 | 0 B |
| 25 fewer BusyBox applets/features | about −13 KB (not adopted) |
| lld identical code folding | +28 KB after xz (reverted) |

What is left is 1,573,888 B of kernel, about 225 KB of initrd (mostly BusyBox) and about 3.9 MB of store. The store is almost entirely the static `nix` binary (3,639,732 B xz) plus the CA bundle (148,332 B xz). The remaining levers all trade away something the goal keeps:

| Lever | Estimated saving | Why it is not taken |
|---|---:|---|
| LTO for Nix | ~10–15% of Nix | GCC 15.3 `lto1` crashes in Nix's meson pre-link; a Clang static toolchain means rebuilding everything, with unknown compatibility |
| Removing Nix subsystems (flakes, repl, `nix` subcommands, fetchers) | 0.5–1 MB | Nix would no longer "still work" in the usual sense |
| Kernel source patches (e.g. un-forcing perf events) | 50–100 KB | Config-level trimming is exhausted (round 10 changed nothing); patching kernel internals is fragile |
| Whole-file xz for the Nix binary instead of 1 MiB squashfs blocks | ~190 KB | Nix would be unpacked into RAM at boot: about 12 MiB that can't be evicted |
| Smaller CA bundle | up to ~140 KB | HTTPS to arbitrary hosts would break |
| Dropping networking/TLS | ~1.3 MB | Explicitly required |

## Current layout

| Part | Bytes |
|---|---:|
| MBR: 440-byte loader + partition table | 512 |
| Partition 1 (type 0xda): bzImage, Linux 6.18.66 | 1,573,888 |
| Partition 1: initrd.xz (BusyBox, init, Nix registration, setup/probe scripts) | ≈225,000 |
| Partition 2: squashfs (xz, 1 MiB blocks): static `nix` + CA bundle | ≈3,867,000 |

## Build and test

```sh
just build    # or: nix-build -> ./result
just check    # QEMU (TCG), offline: base probe + nix-daemon probe
just run      # interactive serial console; for networking add: -nic user,model=virtio-net-pci
```

`nix-build --arg lto false` builds without LTO (step 20), and `--arg compiler '"clang"'` or `'"gcc16"'` switches the compiler for the Nix components.

## Files

| File | Role |
|---|---|
| `default.nix` | Store, initrd, MBR loader and disk image; `.check` boots it twice |
| `nix.nix` | Static Nix build: overrides, compile flags, patches, LTO (`compiler`, `lto`), strip and nuke-refs |
| `busybox.nix` | BusyBox applet list |
| `kernel.nix`, `kernel.defconfig` | Kernel (savedefconfig format) |
| `cmdline` | Kernel command line embedded in the MBR loader |
| `source/mbr.asm` | 440-byte BIOS loader implementing the Linux x86 boot protocol |
| `source/initramfs-init` | Stage 1 (tmpfs root, store overlay) and stage 2 (devpts, loopback, inittab) |
| `source/nix-setup`, `source/udhcpc.script` | `nix.conf`, build users, `--load-db`, GC roots; DHCP event script |
| `source/nix-no-brotli.patch` | Nix patch removing Brotli |
| `source/register.py` | Registration with NAR hashes of the shipped contents |
| `check.py`, `check-nix.py`, `source/nix-probe`, `source/nix-demo.nix` | Boot probes |
