---
id: TASK-13
title: systemd-nix variant
status: Done
assignee: []
created_date: '2026-12-09T22:32:00Z'
updated_date: '2026-12-10T00:15:00Z'
labels: []
dependencies:
  - TASK-12
ordinal: 13000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
systemd baseline plus the same Nix daemon layer as systemd-slim-nix.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces disk; size recorded
- [x] #2 Daemon probe passes; original systemd checks still pass
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
37,470,208 bytes (35.734 MiB) vs systemd 25.273. Base and daemon probes pass at 256 MiB.
<!-- SECTION:NOTES:END -->
