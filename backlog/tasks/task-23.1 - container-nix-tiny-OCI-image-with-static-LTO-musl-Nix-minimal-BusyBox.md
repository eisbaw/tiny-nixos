---
id: TASK-23.1
title: 'container-nix-tiny: OCI image with static LTO musl Nix + minimal BusyBox'
status: Done
assignee: []
created_date: '2026-12-15T21:55:00Z'
updated_date: '2026-12-15T22:25:00Z'
labels: []
dependencies: []
parent_task_id: TASK-23
ordinal: 46000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
New folder container-nix-tiny/: package nix-tiny's static LTO musl Nix binary, minimal BusyBox, CA bundle, and /nix/var/nix store registration as a minimal OCI/Docker image (.tar.gz and .tar.xz measurement). No kernel, no initrd, no bootloader. Test both inside Nix check (OCI layout + rootfs probe) and via podman/unshare on the host.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 container-nix-tiny/ builds standalone (nix-build) and via flake (packages/checks.x86_64-linux.container-nix-tiny)
- [x] #2 Probe verifies nix --version, nix-instantiate --eval, nix-store --verify --check-contents, and building a trivial derivation inside the container
- [x] #3 Exact byte sizes (uncompressed tar, .tar.gz, .tar.xz) recorded in container-nix-tiny/README.md and compared against nix-tiny (4.979 MiB VM)
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Merged container-nix-tiny-mped (35b56d2, a96a85c) to main. Reproducible single-layer OCI+docker-save image: .tar 10,915,840 B, .tar.gz 4,777,580 B (4.556 MiB, -73% vs buildLayeredImage's 17.7 MiB), .tar.xz 3,829,696 B (3.652 MiB, -26.6% vs nix-tiny 5.0 MiB VM). Verified on merged main via nix-build check + podman 5.8.7 load/run.
<!-- SECTION:NOTES:END -->
