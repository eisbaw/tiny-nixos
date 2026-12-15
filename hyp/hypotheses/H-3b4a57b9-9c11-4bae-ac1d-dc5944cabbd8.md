---
id: H-3b4a57b9-9c11-4bae-ac1d-dc5944cabbd8
title: If UEFI is kept, an EFI-stub kernel in a cluster-sized FAT12 efiboot.img (no GRUB, rEFInd or unicode.pf2, no loose /EFI duplicate) saves at least 5 MiB vs the stock UEFI payload
tags:
- iso
- panel-iso
archived: false
created_at: 2026-12-15T14:13:05.269596463+00:00
updated_at: 2026-12-15T14:13:05.269603584+00:00
kind: hypothesis
scope: ''
assumptions: ''
lifecycle: draft
untestable_reason: ''
---
CONFIG_EFI_STUB lets firmware load bzImage as BOOTX64.EFI directly (initrd= on the command line or a built-in cmdline). Stock iso-image.nix duplicates EFI executables inside efiboot.img and outside it, and rounds the FAT image up twice to MiB.

Applies to: any UEFI-enabled ISO variant (TASK-22).

ISO idea panel (2026-12-15; GPT, GLM, Kimi, Grok, Gemini Argon), merged and de-duplicated by the parent. Source proposals:
- argon (~5.5–8.0 MiB on any UEFI-enabled ISO (0 B when makeEfiBootable remains false)): If UEFI El Torito boot (makeEfiBootable) is enabled on any ISO variant, booting the kernel's built-in CONFIG_EFI_STUB directly from a 64 KiB FAT12 efiboot.img instead of iso-image.nix's GRUB2+rEFInd+unicode.pf2 saves ~5.5–8.0 MiB
  When isoImage.makeEfiBootable = true (enabled by default in installation-cd-base.nix:22), nixos/modules/installer/cd-dvd/iso-image.nix:312-498 builds BOTH /EFI on the ISO9660 filesystem AND a duplicate /boot/efi.img FAT image (sized to (usage * 110% / 1M + 1) * 1M >= 4–5 MiB, iso-image.nix:476-481), each containing a 30+ module grub-mkimage EFI binary, unicode.pf2 (2.4 MiB), nixos-grub2-theme (452 KiB), efi-background.png, and refind_x64.efi. For a UEFI-bootable tiny ISO, compiling the kernel with CONFIG_EFI_STUB=y and CONFIG_CMDLINE_BOOL=y (or a 15-line UEFI stub / systemd-boot stub) and pointing El Torito '-eltorito-alt-boot -e boot/linux' (or a minimal FAT12 image referencing the kernel) eliminates GRUB2, unicode.pf2, rEFInd, and the duplicate /EFI + /boot/efi.img copies.
- gpt (~0.5–1.5 MiB for UEFI-enabled hybrid variants): Keeping EFI executable bytes only inside efiboot.img saves at least 0.5 MiB while retaining BIOS and UEFI boot
  nixpkgs/nixos/modules/installer/cd-dvd/iso-image.nix:499 copies grub.cfg and EFI executables into the FAT image, then :998-1002 includes both that image and the external EFI directory in ISO9660. Keep the executable copies only in FAT; retain the external configuration, marker, fonts and other resources that GRUB actually reads through its ISO search path. This targets duplication between two filesystems, which ISO-level hardlink deduplication cannot remove. Estimate 0.5–1.5 MiB, conditional on enabling UEFI; makeEfiBootable itself defaults to false.
- gpt (~0.25–1.75 MiB for UEFI-enabled variants): Sizing efiboot.img from FAT cluster requirements instead of two MiB roundings saves at least 256 KiB
  nixpkgs/nixos/modules/installer/cd-dvd/iso-image.nix:505-510 first rounds apparent contents up to MiB, adds 10%, then rounds upward again with an extra MiB even at an exact boundary. Replace this with a deterministic FAT12/FAT16 capacity calculation or a tested sector-aligned minimum including directory entries, FAT tables and modest headroom. Estimate 0.25–1.75 MiB saved from an uncompressed image embedded directly in the ISO; do not assume FAT32 is appropriate for such small images.