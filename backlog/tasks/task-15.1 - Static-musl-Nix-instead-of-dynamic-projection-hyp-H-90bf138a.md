---
id: TASK-15.1
title: Static musl Nix instead of dynamic projection (hyp H-90bf138a)
status: Done
assignee: []
created_date: '2026-12-10T04:01:00Z'
updated_date: '2026-12-10T04:05:00Z'
labels: []
dependencies: []
parent_task_id: TASK-15
ordinal: 16000
---

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
15,241,216 B (from 19,787,776). Static pkgsStatic Nix, strip --strip-all, nuke-refs; embedded sandbox shell replaces busybox-sandbox-shell. Probes pass.
<!-- SECTION:NOTES:END -->
