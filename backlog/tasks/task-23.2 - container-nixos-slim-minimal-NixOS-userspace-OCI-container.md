---
id: TASK-23.2
title: 'container-nixos-slim: minimal NixOS userspace OCI container'
status: In Progress
assignee: []
created_date: '2026-12-15T21:55:00Z'
updated_date: '2026-12-15T23:39:00Z'
labels: []
dependencies: []
parent_task_id: TASK-23
ordinal: 47000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
New folder container-nixos-slim/: a real NixOS userspace (perlless, slim systemd or busybox activation, no kernel/initrd/bootloader/e2fsprogs) packaged as an OCI/Docker image.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Builds standalone and via flake; passes container probe
- [ ] #2 Exact compressed and uncompressed sizes recorded vs systemd-slim and nixos-real
<!-- AC:END -->
