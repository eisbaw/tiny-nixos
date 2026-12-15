---
id: TASK-22.2
title: 'iso-slim: systemd-slim''s pruned store and custom kernel on an ISO'
status: Done
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-15T22:51:00Z'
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
- [x] #1 Boots from -cdrom with the systemd-slim probe passing
- [x] #2 Per-step ISO byte deltas vs iso-baseline recorded
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Merged iso-slim-mped (c809213) to main. Default appended squashfs ISO: 19,513,344 B (18.609 MiB), 72.457 MiB smaller than iso-baseline (95,490,048 B) and 233,472 B smaller than systemd-slim raw (19,746,816 B) due to fixing -partition_cyl_align off ordering after -isohybrid-mbr. Embedded layout: 19,525,632 B (+12,288 B for CONFIG_ISO9660_FS). Both boot from QEMU -cdrom under TCG and pass the systemd-slim probe.
<!-- SECTION:NOTES:END -->
