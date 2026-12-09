---
id: TASK-4
title: 'busybox-initramfs: derivation build'
status: Done
assignee: []
created_date: '2026-12-09T21:43:00Z'
updated_date: '2026-12-09T22:07:00Z'
labels: []
dependencies:
  - TASK-1
ordinal: 4000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Kernel + initramfs-only BusyBox PID 1, no NixOS store. Self-contained folder with own kernel.config/isolinux.cfg copies.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces disk; size compared to 4,194,304 bytes
- [x] #2 check.py --initramfs-only --memory 32 passes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Rebuilt: 4,194,304 bytes, identical to original. initrd needs xz --lzma2=dict=1MiB (kernel XZ OOM at 32 MiB with -9e default dict). check.py: wait for prompt before sending exit (race with tty echo).
<!-- SECTION:NOTES:END -->
