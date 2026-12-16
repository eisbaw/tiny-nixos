---
id: TASK-22.3
title: 'iso-nix: ISO with a multi-user sandboxed nix-daemon (live, tmpfs overlay)'
status: Done
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-16T00:23:00Z'
labels: []
dependencies:
  - TASK-22.2
parent_task_id: TASK-22
ordinal: 43000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Add the static musl nix-daemon (as in nix-tiny / systemd-slim-nix) to the ISO, store on a tmpfs overlay, so the live ISO can build and substitute. Reuse check-nix.py's two-boot daemon probe adapted to -cdrom.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix-daemon probe (sandboxed build as nobody, verify, GC, rebuild) passes booted from -cdrom
- [x] #2 ISO bytes recorded vs iso-slim
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Merged iso-nix-mped (a1f04b3) to main. ISO: 22,810,624 B (21.754 MiB), only +3.145 MiB over iso-slim (18.609 MiB) and 7.535 MiB smaller than systemd-slim-nix (29.289 MiB). Both base and sandboxed multi-user nix-daemon probes pass from -cdrom under TCG; H-687efcc0 supported.
<!-- SECTION:NOTES:END -->
