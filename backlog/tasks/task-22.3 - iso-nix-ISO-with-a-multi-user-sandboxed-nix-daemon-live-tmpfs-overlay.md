---
id: TASK-22.3
title: 'iso-nix: ISO with a multi-user sandboxed nix-daemon (live, tmpfs overlay)'
status: In Progress
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-15T23:39:00Z'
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
- [ ] #1 nix-daemon probe (sandboxed build as nobody, verify, GC, rebuild) passes booted from -cdrom
- [ ] #2 ISO bytes recorded vs iso-slim
<!-- AC:END -->
