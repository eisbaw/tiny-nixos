# iso-tiny: nix-tiny as a bootable hybrid ISO

[nix-tiny](../nix-tiny/)'s kernel, BusyBox and static LTO musl Nix 2.34.9, packaged as a hybrid El Torito ISO: it boots from a CD-ROM (`-cdrom -boot d`) and, through the isohybrid MBR, as a disk. The ISO is **5,294,080 bytes (5.049 MiB)**, 73,728 B (72 KiB) more than nix-tiny's 5,220,352-byte raw image. Same feature set as nix-tiny: multi-user sandboxed `nix-daemon`, DHCP over virtio-net, HTTPS substitution from cache.nixos.org.

```
just build      # ./result, the default ISO (layout = "initrd")
just size
just check      # TCG: base probe + nix-daemon probe from -cdrom, base probe as a disk
just check squashfs
just matrix     # bytes and a -cdrom boot probe for every xorriso option combination
just run
```

`default.nix` takes `layout` (`"initrd"` or `"squashfs"`) and the three xorriso options priced below (`joliet`, `pad`, `cylAlign`, all `false` by default). The `matrix` attribute builds and boot-tests all eight option combinations from the same file tree.

## Layouts

Booting from CD changes one thing compared to nix-tiny: the kernel and initrd come from El Torito through ISOLINUX, not from the 440-byte MBR loader, and the store is no longer a partition. A CD-ROM has no partitions (Linux's `sr` driver doesn't scan them), so the store needs another way in:

- **`initrd` (default)**: the store is inside the xz initramfs that ISOLINUX loads into RAM. Stage 1 copies it into the tmpfs root, so nothing reads the CD after the boot loader. The kernel is nix-tiny's, unchanged (same derivation), and doesn't need any CD driver.
- **`squashfs`**: nix-tiny's initrd + squashfs split; `store.sqfs` is a file on the ISO9660 volume. Stage 1 mounts `/dev/sr0` (or `/dev/vda` when booted as a disk) as iso9660 at `/iso`, then `store.sqfs` through a loop device, with nix-tiny's tmpfs overlay on top. The kernel needs `CONFIG_ATA=y`, `CONFIG_ATA_PIIX=y` (QEMU `pc`'s IDE controller; ATA selects SCSI), `CONFIG_BLK_DEV_SR=y`, `CONFIG_ISO9660_FS=y` and `CONFIG_BLK_DEV_LOOP=y`, and BusyBox needs `FEATURE_MOUNT_LOOP`.

## Bytes

All sizes are exact, from `just matrix` and `just matrix squashfs` (option defaults). "Container" is the ISO size minus kernel, initrd and store.

| | nix-tiny (raw) | iso-tiny `initrd` | iso-tiny `squashfs` |
|---|---:|---:|---:|
| Kernel (`bzImage`) | 1,573,888 | 1,573,888 | 1,672,192 |
| initrd.xz | 225,560 | 3,476,244 | 226,716 |
| Store squashfs | 3,420,160 | (in initrd) | 3,420,160 |
| ISOLINUX (`isolinux.bin` 43,008 + `ldlinux.c32` 125,776 + `isolinux.cfg` 155) | | 168,939 | 168,939 |
| ISO9660 + El Torito metadata, 2 KiB block rounding | | 75,009 | 74,361 |
| MBR + 512 B sector rounding | 744 | | |
| **Image** | **5,220,352** | **5,294,080** | **5,562,368** |
| Δ vs nix-tiny | | **+73,728** | +342,016 |
| Container (format overhead) | 744 | 243,948 | 243,300 |

The ISO format itself costs 243–244 KB for this payload: 169 KB of ISOLINUX (69%) and 75 KB of ISO9660. The metadata area is 34 blocks (69,632 B): 16 blocks of system area (32 KiB, with the 432-byte isohybrid MBR in block 0), the volume descriptors, path tables, root directory and boot catalog; the rest is rounding each file up to 2 KiB. libisofs leaves blocks 23–32 empty on this image, with or without El Torito or the isohybrid MBR.

The `initrd` layout is only 72 KiB larger than nix-tiny because its payload is 169 KB smaller (one xz stream for the whole root, see below), which pays for most of the ISOLINUX files.

### Layout: whole-root initrd vs squashfs on the ISO (H-87b338f6)

| | `squashfs` | `initrd` | Δ |
|---|---:|---:|---:|
| Kernel | 1,672,192 | 1,573,888 | −98,304 (no ATA/SCSI/sr/iso9660/loop) |
| initrd.xz + store.sqfs | 3,646,876 | 3,476,244 | −170,632 |
| ISO | 5,562,368 | 5,294,080 | **−268,288 (262 KiB)** |

The cost of the `initrd` layout is RAM: the whole root (10,849,280 B of cpio) is in RAM twice during stage 1 (initramfs + tmpfs copy) until `switch_root` frees the first copy, and stays resident afterwards. The nix-daemon probe passes from `-cdrom` at 128 MiB (the checks) and 64 MiB; at 48 MiB the sandboxed build fails with `No space left on device`: tmpfs defaults to half of RAM (24 MiB), and the store takes ~10.8 MB of it. (nix-tiny's squashfs store passed at 48 MiB under KVM; iso-tiny `squashfs` wasn't tried below 128 MiB.)

Compression of the whole-root initrd (xz 5.8.4, `-T1 --check=crc32`, on the 10,849,280-byte cpio):

| xz options | Bytes |
|---|---:|
| `-9e --lzma2=dict=1MiB` (nix-tiny's initrd setting) | 3,934,344 |
| `--x86 --lzma2=preset=9e,dict=1MiB` | 3,561,860 |
| `-9e --lzma2=dict=12MiB` | 3,848,300 |
| **`--x86 --lzma2=preset=9e,dict=12MiB`** (used) | 3,477,508 |
| … `,nice=273` | 3,477,508 |
| … `,pb=0` | 3,482,456 |
| … `,lc=0,lp=0,pb=0` | 3,503,340 |

The BCJ x86 filter is worth 370 KB on the Nix binary; the kernel's initramfs decompressor has it (`CONFIG_XZ_DEC_X86=y`). (Measured before the final stage-1 script, whose initrd is 3,476,244 B.)

### xorriso options (H-3bb00963, H-793ec657)

Every combination was built from the same tree and passed the base boot probe from `-cdrom` (`matrix`); the defaults also pass the nix-daemon probe from `-cdrom` and the base probe as a disk (`check`).

| `-J` (Joliet) | tail pad (no `-no-pad`) | cylinder alignment | `initrd` | `squashfs` |
|:-:|:-:|:-:|---:|---:|
| | | | **5,294,080** | **5,562,368** |
| ✓ | | | 5,294,080 | 5,562,368 |
| | ✓ | | 5,601,280 | 5,869,568 |
| ✓ | ✓ | | 5,601,280 | 5,869,568 |
| | | ✓ | 6,291,456 | 6,291,456 |
| | ✓ | ✓ | 6,291,456 | 6,291,456 |
| ✓ | | ✓ | 6,291,456 | 6,291,456 |
| ✓ | ✓ | ✓ | 6,291,456 | 6,291,456 |

- `-no-pad` removes exactly 307,200 B (150 blocks).
- `-partition_cyl_align off` removes the padding to a whole 1 MiB isohybrid cylinder (64 heads × 32 sectors): 997,376 B on `initrd`, 729,088 B on `squashfs`. With alignment on, the tail pad disappears into the cylinder padding. The option must come **after** `-isohybrid-mbr`, which turns alignment back on: with `-partition_cyl_align off` before it, the `initrd` ISO is 3,072 blocks (6,291,456 B) again.
- Joliet costs 0 bytes: its supplementary volume descriptor, path tables and directory (4 blocks) land in the empty metadata blocks 23–32. `xorriso -toc` confirms the Joliet tree is present. With a handful of files, there's nothing to save.

## Checks

`just check` (`nix-build -E '(import ./. {}).check'`) boots under QEMU TCG with 128 MiB:

1. `check.py --boot cdrom`: root shell from BusyBox init, PID 1 is `/bin/busybox init`, the store comes from the expected place (`initrd`: no iso9660 or squashfs mounted; `squashfs`: `/dev/sr0` on `/iso` as iso9660 and `/nix/.ro-store` as squashfs), the shell respawns after logout, and `poweroff` works.
2. `check-nix.py --boot cdrom`: nix-tiny's daemon probe: `nix-build` as `nobody` through the sandboxed daemon, `nix-store --verify --check-contents`, GC, rebuild, `DAEMON_OK_42`.
3. `check.py --boot disk`: the same ISO as a virtio disk, booted by the isohybrid MBR.

Online substitution was tested by hand for both layouts (from `-cdrom`, `-nic user,model=virtio-net-pci`, 128 MiB): `nix-store -r` of `hello-static` 2.12.3 copied it from `https://cache.nixos.org` with signature checking, and it ran. That test isn't part of `check`, because the build sandbox has no network.

## What wasn't done

- **ISOLINUX is 69% of the format overhead.** An El Torito no-emulation boot image in the style of nix-tiny's `source/mbr.asm` (INT 13h reads of 2 KiB CD sectors at LBAs patched in after layout) could replace `isolinux.bin` + `ldlinux.c32` and bring the `initrd` ISO below nix-tiny's raw image. It isn't done here.
- The `initrd` layout still uses nix-tiny's kernel, which has virtio-blk, squashfs and overlayfs it no longer needs. Removing them would save some bytes, but then the kernel is no longer nix-tiny's.
- No EFI boot, no Joliet, no syslinux tree beyond the two files ISOLINUX needs.
