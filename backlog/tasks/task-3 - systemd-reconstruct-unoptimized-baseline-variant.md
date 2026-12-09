---
id: TASK-3
title: 'systemd: reconstruct unoptimized baseline variant'
status: Done
assignee: []
created_date: '2026-12-09T21:43:00Z'
updated_date: '2026-12-09T22:03:00Z'
labels: []
dependencies:
  - TASK-2
ordinal: 3000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Original 25.27 MiB systemd image source is lost. Reconstruct as systemd-slim minus the optimization steps (no systemd consolidation/strip, no relinked PAM/NSS, no BusyBox applet reuse). Size may not match exactly; document the result honestly.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces systemd disk image
- [x] #2 Size reported and compared to 25.273 MiB
- [x] #3 Boot test passes
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Rebuilt: 26,501,120 bytes = 25.273 MiB, matches original 25.273. Boot check passes (getent/busybox probes dropped, not in baseline store).
<!-- SECTION:NOTES:END -->
