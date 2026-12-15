---
id: TASK-22.4
title: 'iso-tiny: nix-tiny as a bootable ISO'
status: Done
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-15T23:05:00Z'
labels: []
dependencies: []
parent_task_id: TASK-22
ordinal: 44000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Package nix-tiny's kernel, BusyBox and static Nix as a hybrid ISO (El Torito boot instead of the 440-byte MBR loader). Price the ISO9660/El Torito boot overhead in bytes against the 5.0 MiB raw image.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Boots from -cdrom with nix-tiny's probes (including online substitution) passing
- [x] #2 ISO bytes and ISO-format overhead vs nix-tiny raw recorded
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Merged iso-tiny-mped (071f145, 5e7d0ff) to main. Default whole-root xz initrd ISO: 5,294,080 B (5.049 MiB), only +73,728 B (+72 KiB) over nix-tiny raw (5,220,352 B). Squashfs layout: 5,562,368 B (+334 KiB). Both pass base probe, nix-daemon sandbox probe, disk-boot probe, and online HTTPS substitution from cache.nixos.org. Recorded hyp outcomes for H-b9fb456f, H-87b338f6, H-793ec657, H-3bb00963.
<!-- SECTION:NOTES:END -->
