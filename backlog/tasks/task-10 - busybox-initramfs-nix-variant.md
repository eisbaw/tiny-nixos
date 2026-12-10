---
id: TASK-10
title: busybox-initramfs-nix variant
status: Done
assignee: []
created_date: '2026-12-09T22:32:00Z'
updated_date: '2026-12-09T23:21:00Z'
labels: []
dependencies:
  - TASK-9
ordinal: 10000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
busybox-initramfs plus a squashfs partition holding only the slim Nix closure, writable tmpfs overlay over /nix/store, nixbld users, nix-daemon respawned by inittab.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces disk; size recorded
- [x] #2 Daemon probe passes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
19,787,776 bytes (18.871 MiB). Needed: switch_root to a mode-755 tmpfs (sandbox cannot pivot_root off initramfs rootfs; refuses world-writable /), devpts mount, glibc nss_files/nss_dns in projection, daemon log off the console.
<!-- SECTION:NOTES:END -->
