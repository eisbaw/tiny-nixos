---
id: TASK-23
title: 'Container variants: minimal OCI/Docker NixOS and Nix images'
status: In Progress
assignee: []
created_date: '2026-12-15T21:55:00Z'
updated_date: '2026-12-15T21:55:00Z'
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
- [ ] #1 Each container variant builds a valid OCI/Docker tarball standalone and via the flake
- [ ] #2 Each container variant passes an automated execution check (running shell + Nix/NixOS probe inside the container rootfs)
- [ ] #3 Compressed and uncompressed sizes recorded in README and hyp
<!-- AC:END -->
