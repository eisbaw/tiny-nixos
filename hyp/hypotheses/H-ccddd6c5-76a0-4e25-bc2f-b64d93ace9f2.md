---
id: H-ccddd6c5-76a0-4e25-bc2f-b64d93ace9f2
title: A custom MBR boot loader (Linux x86 boot protocol, INT13h extended reads, INT15h block moves) loading a raw kernel and initrd from fixed sectors replaces FAT + SYSLINUX and saves at least 150 KB
tags:
- size
- boot
- bootloader
archived: false
created_at: 2026-12-10T05:19:59.754074940+00:00
updated_at: 2026-12-10T05:20:00.579778504+00:00
kind: hypothesis
scope: nix-tiny on QEMU pc / SeaBIOS, BIOS boot
assumptions: ''
lifecycle: investigating
untestable_reason: ''
---
Removes ldlinux.sys (68,096 B), ldlinux.c32 (125,776 B), syslinux.cfg, FAT metadata and cluster slack. Real hardware BIOSes might lack INT13h extensions or E801; only QEMU/SeaBIOS is in scope.