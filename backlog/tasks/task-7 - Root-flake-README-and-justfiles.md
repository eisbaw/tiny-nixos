---
id: TASK-7
title: Root flake, README and justfiles
status: Done
assignee: []
created_date: '2026-12-09T21:43:00Z'
updated_date: '2026-12-09T22:21:00Z'
labels: []
dependencies:
  - TASK-2
  - TASK-3
  - TASK-4
  - TASK-5
  - TASK-6
ordinal: 7000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Root flake.nix exposing each variant's image and checks; per-folder justfile; root justfile importing folder justfiles as modules; root README.md with measured sizes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix flake check / nix build .#<variant> works for all variants
- [x] #2 just --list at root shows each folder module
- [x] #3 README table reflects rebuilt sizes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
flake.nix: packages (5 variants + default linkFarm), checks (QEMU boot per variant), devShell (just qemu python3). Root justfile mods each folder justfile; just --list --list-submodules verified. READMEs rewritten with rebuilt sizes.
<!-- SECTION:NOTES:END -->
