---
id: TASK-21
title: 'nixos-real + nixos-real-initrdless: panel batch 2 reductions'
status: In Progress
assignee: []
created_date: '2026-12-14T15:59:00Z'
labels: []
dependencies: []
ordinal: 39000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Implement the census-backed, low-risk filed hypotheses (panel4/panel3) on both tested variant folders, measure after each step, keep all gates green. Glibc-rebuild ideas (gconv/libidn2/glibc-bin) and python -Os/LTO are deferred to a separate decision. Real-NixOS semantics preserved: nix-shell -p, nixos-rebuild switch, generations, rollback, auth, sandboxed builds, clean journals.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Each implemented hypothesis verified by referrer/falsification checks before and after; no test disabled; no post-registration mutation
- [ ] #2 Offline three-boot gates pass on every affected candidate (nixos-real default+musl, nixos-real-initrdless default+musl)
- [ ] #3 Online five-boot gates pass on at least nixos-real and nixos-real-initrdless default variants; musl online if time allows
- [ ] #4 Measured raw/NAR deltas per step and cumulative for all four candidates; READMEs/hyp/backlog updated; tested checkpoints committed
- [ ] #5 glibc-override hypotheses not attempted (deferred with rationale); any blocker reported precisely with evidence
<!-- AC:END -->
