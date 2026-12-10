---
id: TASK-15
title: 'nix-tiny: minimal-size image with working nix-daemon'
status: In Progress
assignee: []
created_date: '2026-12-10T04:01:00Z'
updated_date: '2026-12-10T04:02:00Z'
labels: []
dependencies: []
ordinal: 15000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal: smallest bootable image (no systemd, small RAM) where nix-daemon multi-user sandboxed builds still pass check-nix.py. Start: busybox-initramfs-nix 19,787,776 B. Hypotheses/evidence tracked in hyp/ (hyp status).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 nix-tiny builds, check.py + check-nix.py pass at 128 MiB or less
- [ ] #2 Size history and each technique's measured saving documented in nix-tiny/README.md
<!-- AC:END -->
