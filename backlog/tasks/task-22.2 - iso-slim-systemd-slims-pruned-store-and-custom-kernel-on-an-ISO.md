---
id: TASK-22.2
title: 'iso-slim: systemd-slim''s pruned store and custom kernel on an ISO'
status: In Progress
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-15T21:55:00Z'
labels: []
dependencies:
  - TASK-22.1
parent_task_id: TASK-22
ordinal: 42000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Package the systemd-slim system (custom kernel config, projected/pruned store, NixOS activation, systemd PID 1) as a bootable hybrid ISO and measure ISO bytes vs iso-baseline, step by step (kernel config, store projection, compression).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Boots from -cdrom with the systemd-slim probe passing
- [ ] #2 Per-step ISO byte deltas vs iso-baseline recorded
<!-- AC:END -->
