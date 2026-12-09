---
id: TASK-2
title: 'systemd-slim: pure Nix derivation build'
status: Done
assignee: []
created_date: '2026-12-09T21:43:00Z'
updated_date: '2026-12-09T21:59:00Z'
labels: []
dependencies:
  - TASK-1
ordinal: 2000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Convert systemd-slim/build (impure bash reading /nix/store) into sandboxed derivations: kernel, plugins, projected store, initrd, squashfs, disk image. Folder self-contained.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build of systemd-slim produces a disk image
- [x] #2 Disk size reported and compared to 18.832 MiB (19,746,816 bytes)
- [x] #3 check.py boot test passes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Rebuilt image: 19,746,816 bytes — identical size to original (18.832 MiB); identical partition layout (squashfs partition 30376 sectors). Bytes differ (gcc 15.3 vs Debian 14.2 kernel, timestamps). Sandboxed QEMU check passes (VERIFIED_63072). Replaced impure build/shell.nix with default.nix + kernel.nix.
<!-- SECTION:NOTES:END -->
