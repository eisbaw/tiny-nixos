---
id: TASK-16.3
title: 'GCC lto1 crash: reduce and identify cause'
status: Done
assignee: []
created_date: '2026-12-10T10:17:00Z'
updated_date: '2026-12-10T13:29:00Z'
labels: []
dependencies: []
parent_task_id: TASK-16
ordinal: 32000
---

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Reduced: 2 TUs (signals.cc+url.cc). Trigger: -ffat-lto-objects on the incremental g++ -r LTO link; same on GCC 15.3 and 16.2. Matches GCC PR ipa/101625 (open). Second ICE without fat at -r: add_symbol_to_partition_1. Workaround: pre-link with -fno-lto -fno-use-linker-plugin (ld -r concatenates .gnu.lto_ sections), compile fat so the archive index has symbols; one real LTO at the final link.
<!-- SECTION:NOTES:END -->
