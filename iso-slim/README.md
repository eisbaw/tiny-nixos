# iso-slim: systemd-slim as a hybrid ISO that boots from -cdrom

This is `systemd-slim` packaged as a hybrid BIOS ISO (isolinux El Torito, isohybrid MBR). It keeps the same Linux 6.18.66 kernel config, the same boot-traced and pruned NixOS 26.05 store (same `toplevel.txt` and `store-manifest.json.gz`), the same NixOS activation and systemd 260.5 as PID 1. It boots from QEMU `-cdrom -boot d` as the only drive.

The ISO is **19,513,344 bytes (18.609 MiB)**:

| Image | Bytes | MiB | vs iso-slim |
|---|---:|---:|---:|
| `iso-baseline` (siraben's smallest NixOS ISO, same pin) | 95,490,048 | 91.066 | +75,976,704 (+72.457 MiB, 4.89x) |
| `systemd-slim` (raw disk, boots only as virtio disk) | 19,746,816 | 18.832 | +233,472 |
| **`iso-slim`** (default: appended squashfs partition) | **19,513,344** | **18.609** | 0 |
| `iso-slim`, `layout = "embedded"` (squashfs as `/store.sqfs` in ISO9660) | 19,525,632 | 18.621 | +12,288 |
| `iso-slim`, `pad = true` (xorriso default tail pad and cylinder alignment) | 20,054,016 | 19.125 | +540,672 |

The `-cdrom` probe passes for both layouts. The ISO is 233,472 B *smaller* than systemd-slim's disk, even though the kernel grew by 98,304 B. That is because systemd-slim's `-partition_cyl_align off` never took effect (see below).

Contents of the default ISO: an ISO9660 session of 3,960,832 B (bzImage 3,007,488, `initrd.xz` 709,736, `ldlinux.c32` 125,776, `isolinux.bin` 43,008, `isolinux.cfg`, `boot.cat`, and directory and volume descriptors), then MBR partition 2 (type 0x83) of 15,552,512 B. That partition is the xz squashfs store: 15,549,170 B used, padded to 4 KiB by mksquashfs.

## Run

```sh
just build     # or: nix-build          -> ./result is the .iso file
just size
just check     # or: nix-build -E '(import ./. {}).check'   (QEMU -cdrom -boot d, TCG)
just run       # interactive serial console (Ctrl-A X quits)
just compare   # builds and sizes the default, embedded and padded variants
```

The alternatives are arguments to `default.nix`. Use `nix-build --argstr layout embedded` and `nix-build --arg pad true`, or `nix-build -E '(import ./. { layout = "embedded"; }).check'`.

## What -cdrom needed (deltas vs systemd-slim)

systemd-slim's image is already an isohybrid ISO, and from `-cdrom` SeaBIOS boots its El Torito record: isolinux loads the kernel and initrd. Its kernel has no ATA, SCSI or CD driver, though, and its stage 1 waits for `/dev/vda2`, so it panics after 10 s ("Attempted to kill init"). The changes:

1. **Kernel** (`cdromConfig` in `default.nix`; `kernel.config` is byte-identical to systemd-slim's). QEMU's default i440fx machine exposes `-cdrom` as ATAPI on the PIIX3 IDE controller. The config enables `ATA`, `ATA_SFF`, `ATA_BMDMA`, `ATA_PIIX`, `SCSI` and `BLK_DEV_SR` (selects `CDROM`). It disables the olddefconfig defaults that a PIIX ATAPI drive does not use: `SCSI_PROC_FS`, `BLK_DEV_BSG`, `SCSI_LOWLEVEL`, `ATA_VERBOSE_ERROR`, `ATA_FORCE`, `ATA_ACPI` and `SATA_PMP`. Left on, those cost 8,192 B. The bzImage grows from 2,909,184 to 3,007,488 B (+98,304). `kernel.nix` now takes `extraConfig` lines and fails the build if olddefconfig drops any of them, which happens when a dependency is unmet. The embedded layout also needs `ISO9660_FS` (with `JOLIET` and `ZISOFS` off), which adds 12,288 B to the bzImage.
2. **Stage 1** (`early-init`, layout substituted at build time). It waits up to 30 s for `/dev/sr0`. Then:
   - *appended*: Linux never partition-scans a CD-ROM (sr disks have one minor), so there is no `/dev/sr0p2`. Stage 1 checks the MBR signature and partition 2's type (0x83), reads partition 2's start LBA from the MBR written by xorriso, and runs `losetup -r -o <start*512> /dev/loop0 /dev/sr0`. It then mounts squashfs from `/dev/loop0`. No offset is baked in at build time, so the partition table is the single source of truth.
   - *embedded*: it mounts `/dev/sr0` as iso9660 on `/iso` (visible after switch-root, like iso-baseline) and loop-mounts `/iso/store.sqfs`.

   It adds the BusyBox `od` and `losetup` applet links. Everything after the store mount is unchanged from systemd-slim.
3. **xorriso option order.** `-partition_cyl_align off` now comes *after* `-isohybrid-mbr`. In xorriso's mkisofs emulation, `-isohybrid-mbr` re-enables cylinder alignment and silently undoes an earlier `off`. systemd-slim's command line has `off` first, and libisofs logs `Aligned image size to cylinder size by N blocks` (its ISO9660 session is padded to 4 MiB). The build now fails if that note appears while `pad = false`.
4. **Guest RAM is 256 MiB** (systemd-slim: 128). From the CD, 128 MiB reaches multi-user.target but crawls: minutes per unit, and `Timed out waiting for device /dev/ttyS0` drops the serial getty. 256 and 512 MiB both pass in about 2 minutes under TCG. Not verified: the likely cause is double page caching (buffered loop over `sr0`, then squashfs on top) plus slow emulated ATAPI reads. A virtio disk has no loop layer. The minimum between 128 and 256 MiB was not searched.

The NixOS configuration (`experiment.nix`) is unchanged, so the store is too. Its fstab still names `/dev/vda2` for `/nix/store`. That entry is inert because stage 1 mounts the store before systemd starts. The probe confirms no failed units and `is-system-running` = `running`.

## Hypotheses

- **H-e3952fcd** (iso-slim at least 40 MiB smaller than iso-baseline): **supported.** It is 72.457 MiB smaller, and 18.609 MiB is well under the predicted at most ~51 MiB.
- **H-f30f1938** (appended partition costs at least 32 KiB more than an embedded file): **refuted.** On identical payloads (same kernel and initrd, run by hand with xorriso 1.5.6), the two layouts are byte-for-byte the same size, 19,511,296 B. Without alignment, the appended partition starts at the next 2 KiB block. Like a file in the session, it is 2 KiB-granular, and the MBR is written anyway by `-isohybrid-mbr`. The extra directory record fits in the existing root directory block. With cylinder alignment on, both are padded to a 1 MiB boundary as well.
- **H-8fe58198** (appended saves at least 16 KiB net, because the kernel needs no ISO9660 reader): **direction confirmed, threshold refuted.** The whole net difference is the kernel: `ISO9660_FS` adds 12,288 B to the bzImage, and the ISO grows by exactly 12,288 B. That is 12 KiB, below 16 KiB.
- **H-3bb00963** (`-no-pad` plus disabled cylinder alignment removes at least 300 KiB): **supported for -cdrom.** It removes 540,672 B: the 300 KiB tail pad (307,200 B) plus 114 blocks (233,472 B) of 1 MiB cylinder alignment. Under TCG the `-cdrom` boot shows no I/O errors at the unpadded end of the device. *Not tested:* booting the ISO as a disk. Stage 1 only looks for `/dev/sr0`, so the hybrid MBR is unexercised here.

## Validation

`check.py` is systemd-slim's probe booted with `-cdrom <iso> -boot d` (TCG, 256 MiB, 600 s bound). It checks serial autologin, UID 0, systemd as PID 1, NixOS 26.05, `uname -r` 6.18.66, multi-user.target, `is-system-running --wait` = `running`, a PAM session ID, and the NSS lookups. It also asserts that the boot came from the CD:

- `/dev/sr0` exists and `/dev/vda` does not
- `/dev/loop0` is the squashfs on `/nix/store`
- `loop0`'s backing file is `/dev/sr0` (appended, offset 3,960,832) or `/iso/store.sqfs` (embedded, `/iso` is iso9660 on `/dev/sr0`)
- `systemctl list-units --failed` is empty

Not done here: per-step ISO deltas *inside* the iso-baseline stack (iso-baseline with this kernel, or with the pruned store, alone), the minimum guest RAM, and disk-mode boot.
