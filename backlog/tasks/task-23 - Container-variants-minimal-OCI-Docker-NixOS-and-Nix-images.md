---
id: TASK-23
title: 'Container variants: minimal OCI/Docker NixOS and Nix images'
status: Done
assignee: []
created_date: '2026-12-15T21:55:00Z'
updated_date: '2026-12-16T00:23:00Z'
labels: []
dependencies: []
ordinal: 45000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Add minimal OCI/Docker container image variants (no kernel, no initrd, no bootloader — pure userspace Nix/NixOS) to price what the kernel + boot stack costs vs userspace alone. Every container variant is a self-contained folder with its own pin.nix, default.nix, check, justfile module, and README.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Each container variant builds a valid OCI/Docker tarball standalone and via the flake
- [x] #2 Each container variant passes an automated execution check (running shell + Nix/NixOS probe inside the container rootfs)
- [x] #3 Compressed and uncompressed sizes recorded in README and hyp
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Both OCI container variants completed, verified via nix check + rootless podman, wired into flake/justfile/README/sizes.svg, and recorded in hyp: container-nix-tiny (3.652 MiB xz / 4.556 MiB gz) and container-nixos-slim (glibc 30.450 MiB xz / 55.517 MiB gz; musl 19.926 MiB xz / 37.951 MiB gz).
<!-- SECTION:NOTES:END -->
