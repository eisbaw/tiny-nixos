---
id: TASK-23.2
title: 'container-nixos-slim: minimal NixOS userspace OCI container'
status: Done
assignee: []
created_date: '2026-12-15T21:55:00Z'
updated_date: '2026-12-16T00:23:00Z'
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
- [x] #1 Builds standalone and via flake; passes container probe
- [x] #2 Exact compressed and uncompressed sizes recorded vs systemd-slim and nixos-real
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Merged container-nixos-slim-mped (1e44870, 3c4bbc4) to main. glibc: 164.5 MB closure (-26.5% vs nixos-real), 58.2 MB .tar.gz, 31.9 MB .tar.xz; musl: 108.7 MB closure (-51.4%), 39.8 MB .tar.gz, 20.9 MB .tar.xz. Both pass nix check and rootless podman; H-c7a745c3 supported.
<!-- SECTION:NOTES:END -->
