---
id: TASK-17.2
title: 'nixos-real: remove glibc after dependency reduction'
status: To Do
assignee: []
created_date: '2026-12-11T12:16:00Z'
labels: []
dependencies:
  - TASK-17.1
parent_task_id: TASK-17
ordinal: 35000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Ordered MPED milestone 2, only after the verified dependency-removal commit. Audit actual ELF interpreters/versioned symbols and explicit source/runtime references for nixos-rebuild (Python), switch-to-configuration (Rust), nixos-init (C++) and the remaining package set. Remove optional glibc-only dependencies, port/relink essential helpers or build the genuine musl target; never delete required NixOS behavior to claim success. Keep the tested baseline if a blocker remains.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Per-tool glibc audit identifies real hard requirements vs incidental package references, with actionable replacements recorded in hyp
- [ ] #2 A candidate target root and initrd contain no glibc runtime or glibc ELF interpreter/version requirements; native build-tool and later shell-package costs are reported separately
- [ ] #3 Full five-boot online tests, sandboxed builds, C compilation, switching, rollback, new-generation reboot and store integrity pass on a retained candidate
- [ ] #4 No required helpers, authentication, networking, generations or test checks are removed; failures are reduced and recorded rather than bypassed
- [ ] #5 Measured commits/hyp/README and a durable handoff exist, or a precise named blocker preserves the last tested default without a false win
<!-- AC:END -->
