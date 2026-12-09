---
id: TASK-6
title: 'busybox-with-nix: derivation build'
status: Done
assignee: []
created_date: '2026-12-09T21:43:00Z'
updated_date: '2026-12-09T22:14:00Z'
labels: []
dependencies:
  - TASK-5
ordinal: 6000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
busybox-activation plus Nix 2.28.3 closure registered at boot (add-nix, closure, pack). Self-contained.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces disk; size compared to 33,140,736 bytes
- [x] #2 check.py passes (offline nix build + profile install in guest)
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Rebuilt: 33,140,736 bytes, identical; squashfs partition 56536 sectors identical. Nix closure sourced purely from official nix-2.28.3 installer tarball (fetchurl, hashed) — its store paths are exactly source/closure; registration derived from installer .reginfo. Replaced add-nix/pack with default.nix + source/closure.py. Guest probe NIX_OK_42 passes.
<!-- SECTION:NOTES:END -->
