---
id: H-b9fb456f-ef2e-4288-aa5a-9da7db0ee0a8
title: iso-tiny (nix-tiny's kernel, initrd and store as an El Torito ISO without Joliet, EFI or the syslinux tree) is at most 300 KiB larger than nix-tiny's 5,220,352-byte raw image
tags:
- iso
- panel-iso
archived: false
created_at: 2026-12-15T14:13:56.955698136+00:00
updated_at: 2026-12-15T14:13:56.955704091+00:00
kind: hypothesis
scope: ''
assumptions: ''
lifecycle: draft
untestable_reason: ''
---
Prices the ISO format itself: El Torito catalog, ISO9660 metadata, the boot loader and padding, against the raw image with its 440-byte MBR loader.

Applies to: iso-tiny (TASK-22). Related: H-797192aa, H-ccddd6c5.

ISO idea panel (2026-12-15; GPT, GLM, Kimi, Grok, Gemini Argon), merged and de-duplicated by the parent. Source proposals:
- grok (caps the ISO overhead at ~300 KiB versus 5,220,352 B (overhead, not a reduction of the raw image)): iso-tiny's El Torito ISO is at most 300 KiB larger than the 5,220,352-byte raw image if it reuses the same kernel, initrd.xz and squashfs and omits Joliet, EFI and the full syslinux tree
  nix-tiny/README.md step 3 saved 428,544 B by leaving ISO9660 (cylinder padding) and step 8 saved another 261,120 B by dropping FAT+SYSLINUX for a 440-byte MBR. Those savings do not all come back on a -cdrom ISO: xorriso -partition_cyl_align off -no-pad (already used in systemd-slim/default.nix:35) removes the cylinder pad that H-797192aa blamed. Remaining ISO tax is isolinux.bin (43,008) + ldlinux.c32 (125,776) + boot catalog + 2 KiB extent padding + Rock Ridge records for a handful of files. iso-tiny cannot use the 440-byte loader as El Torito: that loader is an MBR INT13h program (nix-tiny/source/mbr.asm), not an isolinux image. CONFIG_ISO9660_FS is absent from nix-tiny/kernel.defconfig, so the ISO must still be a hybrid the BIOS loader reads via El Torito, with the store either as an embedded file (needs iso9660 or a loop) or the kernel must gain iso9660. The byte claim assumes the three payloads are bit-identical and only the container changes.