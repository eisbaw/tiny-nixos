---
id: TASK-23.1
title: 'container-nix-tiny: OCI image with static LTO musl Nix + minimal BusyBox'
status: In Progress
assignee: []
created_date: '2026-12-15T21:55:00Z'
updated_date: '2026-12-15T21:55:00Z'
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
- [ ] #1 container-nix-tiny/ builds standalone (nix-build) and via flake (packages/checks.x86_64-linux.container-nix-tiny)
- [ ] #2 Probe verifies nix --version, nix-instantiate --eval, nix-store --verify --check-contents, and building a trivial derivation inside the container
- [ ] #3 Exact byte sizes (uncompressed tar, .tar.gz, .tar.xz) recorded in container-nix-tiny/README.md and compared against nix-tiny (4.979 MiB VM)
<!-- AC:END -->
