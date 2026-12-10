---
id: TASK-8
title: Slim pinned Nix for daemon variants
status: Done
assignee: []
created_date: '2026-12-09T22:32:00Z'
updated_date: '2026-12-10T00:15:00Z'
labels: []
dependencies: []
ordinal: 8000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Requirement: every variant must be able to run nix-daemon (multi-user, nixbld build users, sandbox=true). Use pinned 26.05 Nix (nixComponents_2_34, 2.34.9) with nix-store withAWS=false; measure closure vs stock 2.34.9 and vs the 2.28.3 installer closure.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix-cli without AWS builds from the pin
- [x] #2 Closure size measured and recorded (paths, NAR bytes, xz squashfs bytes)
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
nix-cli 2.34.9 without AWS (nix-store withAWS=false) and Boost without ICU (overlay). Whole-path closure: 47 paths, xz squashfs ~39 MiB with ICU / file-level projection (project-nix.py: CLI + sandbox shell + ldd libs + nss_files/dns) yields 14.9 MiB store partition in busybox-initramfs-nix.
<!-- SECTION:NOTES:END -->
