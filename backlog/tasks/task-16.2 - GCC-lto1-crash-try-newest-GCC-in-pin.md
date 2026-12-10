---
id: TASK-16.2
title: 'GCC lto1 crash: try newest GCC in pin'
status: Done
assignee: []
created_date: '2026-12-10T10:17:00Z'
updated_date: '2026-12-10T13:29:00Z'
labels: []
dependencies: []
parent_task_id: TASK-16
ordinal: 31000
---

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
GCC 16.2.0: (1) Nix 2.34.9 fails to compile: unix/file-descriptor.cc uses SYS_close_range without <sys/syscall.h>; GCC<=15 libstdc++ bits/atomic_wait.h included <syscall.h>, GCC 16 does not. Fixed in nix.nix (compiler=gcc16 postPatch). (2) Same lto1 ICEs as 15.3: modref_tree::merge with -ffat-lto-objects at the -r prelink; add_symbol_to_partition_1 (lto-partition.cc:248) without it, in nix-expr.
<!-- SECTION:NOTES:END -->
