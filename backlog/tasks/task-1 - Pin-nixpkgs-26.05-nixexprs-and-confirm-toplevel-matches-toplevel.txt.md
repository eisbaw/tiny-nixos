---
id: TASK-1
title: Pin nixpkgs 26.05 nixexprs and confirm toplevel matches toplevel.txt
status: Done
assignee: []
created_date: '2026-12-09T21:43:00Z'
updated_date: '2026-12-09T21:45:00Z'
labels: []
dependencies: []
ordinal: 1000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Shared pin (fetchTarball with hash) copied into every variant folder; flake input at root. Evaluating experiment.nix must yield the store path in systemd-slim/toplevel.txt, otherwise the store manifest and hard-coded init paths are invalid.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix eval of experiment.nix toplevel equals /nix/store/8qs08g09sxyc5r0dy3kmkdvs4lrr90m8-nixos-system-nixos-26.05.15577.02c2b5b48355
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
systemd-slim/pin.nix fetchTarball (sha256 0av8j77…) evaluates experiment.nix to the exact toplevel in toplevel.txt.
<!-- SECTION:FINAL_SUMMARY:END -->
