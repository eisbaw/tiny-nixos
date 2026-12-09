---
id: TASK-5
title: 'busybox-activation: derivation build'
status: Done
assignee: []
created_date: '2026-12-09T21:43:00Z'
updated_date: '2026-12-09T22:13:00Z'
labels: []
dependencies:
  - TASK-1
ordinal: 5000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
BusyBox PID 1 running pinned NixOS prepare-root/activate over a projected store (project.py). Self-contained.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces disk; size compared to 8,454,144 bytes
- [x] #2 check.py --memory 64 passes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Rebuilt: 8,454,144 bytes, identical to original; squashfs partition 8320 sectors identical. Boot check passes.
<!-- SECTION:NOTES:END -->
