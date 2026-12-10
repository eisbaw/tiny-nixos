---
id: TASK-11
title: busybox-activation-nix variant
status: Done
assignee: []
created_date: '2026-12-09T22:32:00Z'
updated_date: '2026-12-09T23:21:00Z'
labels: []
dependencies:
  - TASK-9
ordinal: 11000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
busybox-activation plus slim Nix closure, store overlay, nixbld users and nix-daemon under BusyBox init. Existing busybox-with-nix (single-user, 2.28.3, no daemon) stays unchanged.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces disk; size recorded
- [x] #2 Daemon probe passes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
22,765,568 bytes (21.711 MiB) vs busybox-activation 8.062 MiB. Base activation probe and daemon probe pass.
<!-- SECTION:NOTES:END -->
