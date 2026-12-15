---
id: TASK-24
title: >-
  nixos-real + nixos-real-initrdless: VM slimming batch 3 (vconsole/kbd,
  initrd-dbus, System.map, shadow/ncurses, ext4-1k candidate)
status: In Progress
assignee: []
created_date: '2026-12-15T21:55:00Z'
updated_date: '2026-12-15T21:55:00Z'
labels: []
dependencies: []
ordinal: 48000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Test and apply the next wave of non-glibc-rebuild hyp drafts on nixos-real and nixos-real-initrdless (default + musl candidates): H-9e0f43e4/H-432645db (console.enable=false + withVConsole=false using the getty backport proven in iso-baseline/pin-compat.nix), H-6113d781 (boot.initrd.systemd.dbus.enable=false on nixos-real), H-55ec31c5 (drop System.map from runtime kernel output), H-3aab0cea (shadow bin allowlist), H-2fae21de (ncurses compiler tools), and evaluate H-1f47d73b (1 KiB ext4 block size) as a measured candidate.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Each tested hypothesis has before/after NAR and raw disk measurements and referrer/falsification checks
- [ ] #2 Offline 3-boot checks pass on all affected variants (nixos-real default+musl, nixos-real-initrdless default+musl)
- [ ] #3 READMEs updated and tested checkpoints committed on branch vm-batch3-mped
<!-- AC:END -->
