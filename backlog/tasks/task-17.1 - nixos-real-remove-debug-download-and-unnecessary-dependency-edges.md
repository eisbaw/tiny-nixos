---
id: TASK-17.1
title: 'nixos-real: remove debug-download and unnecessary dependency edges'
status: In Progress
assignee: []
created_date: '2026-12-11T12:08:00Z'
updated_date: '2026-12-11T12:16:00Z'
labels: []
dependencies: []
parent_task_id: TASK-17
ordinal: 34000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Ordered MPED milestone 1. Implement the supported elfutils debuginfod removal while preserving libelf/BPF/IP tools and static Nix HTTPS. Remove additional demonstrably unnecessary package dependencies only when the retained shell/build/switch/rollback contract is verified. Record measured NAR/raw sizes in hyp; commit a working checkpoint before the glibc phase.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The debug-download HTTP/TLS stack is absent where exclusively retained by debuginfod, with an explicit runtime reference audit
- [ ] #2 The full five-boot online test, including nix-shell C compilation, sandboxed builds, switching, rollback and locally built generation boot, passes on the retained checkpoint
- [ ] #3 Image source stays pure Nix and unchanged installed store hashes verify; NAR/raw/online working-set measurements and hypothesis judgments are recorded
- [ ] #4 A tested milestone commit and clean durable handoff exist before phase 2
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Implementation topology: one tightly coupled nixos-real package-graph/configuration/validation seam, executed as two serial milestones. A single manual worktree and one MPED writer at a time avoids overlapping configuration.nix/default.nix/musl.nix/tests ownership. Phase 2 consumes phase 1 tested commits; no parallel mutation or root-checkout edits. Parent reviews/integrates after durable handoff. Native tool package-set changes must not accidentally force a GHC/LLVM world rebuild.
<!-- SECTION:NOTES:END -->
