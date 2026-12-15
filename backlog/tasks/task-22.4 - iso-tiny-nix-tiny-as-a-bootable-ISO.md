---
id: TASK-22.4
title: 'iso-tiny: nix-tiny as a bootable ISO'
status: In Progress
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-15T21:55:00Z'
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
- [ ] #1 Boots from -cdrom with nix-tiny's probes (including online substitution) passing
- [ ] #2 ISO bytes and ISO-format overhead vs nix-tiny raw recorded
<!-- AC:END -->
