---
id: TASK-14
title: Wire -nix variants into flake, justfiles and README
status: Done
assignee: []
created_date: '2026-12-09T22:32:00Z'
updated_date: '2026-12-10T00:21:00Z'
labels: []
dependencies:
  - TASK-10
  - TASK-11
  - TASK-12
  - TASK-13
ordinal: 14000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Add the four -nix variants to flake packages/checks and root justfile modules; README table gains a with-daemon column/rows; note busybox-with-nix predates the daemon requirement.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix flake check passes for all nine variants
- [x] #2 README table lists all variants with rebuilt sizes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
flake: 9 packages + 9 checks, all pass (markers verified per check output). Root justfile mods all 9 folders. README table: base | -nix sibling sizes.
<!-- SECTION:NOTES:END -->
