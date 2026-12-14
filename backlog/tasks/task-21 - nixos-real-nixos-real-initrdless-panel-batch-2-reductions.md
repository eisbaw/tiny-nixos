---
id: TASK-21
title: 'nixos-real + nixos-real-initrdless: panel batch 2 reductions'
status: Done
assignee: []
created_date: '2026-12-14T15:59:00Z'
updated_date: '2026-12-14T18:32:00Z'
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
- [x] #1 Each implemented hypothesis verified by referrer/falsification checks before and after; no test disabled; no post-registration mutation
- [x] #2 Offline three-boot gates pass on every affected candidate (nixos-real default+musl, nixos-real-initrdless default+musl)
- [x] #3 Online five-boot gates pass on at least nixos-real and nixos-real-initrdless default variants; musl online if time allows
- [x] #4 Measured raw/NAR deltas per step and cumulative for all four candidates; READMEs/hyp/backlog updated; tested checkpoints committed
- [x] #5 glibc-override hypotheses not attempted (deferred with rationale); any blocker reported precisely with evidence
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch nr-batch2-mped (base edaefe6). Implemented: H-c06b6cf6 coreutils unify, H-8b42d597 PATH pass 3, H-ddd69c2c shadow w/o libbsd+tcb, H-d314f204 systemd file diet (kept systemd-creds/factory-reset/validatefs/ssh-proxy: referenced), H-5d812e81 e2fsprogs tools, H-c35203ed no sw/lib+sbin (asserted), H-c112a0e4 udev PATH=[coreutils]; musl only: H-bd27cb52 bash loadables, H-56d0621c pcre2 (grep -P removed, separate revertable commit 2065380). Falsified: H-c942d030 (python3Minimal ships no .pyc). Not achievable on glibc: bash loadables (duplicate or world rebuild), pcre2 (bootstrap gnugrep). Deferred (hyp gaps): H-2605c32f, H-092d8020, H-af2ec10a, H-5351f27b. check.py gained per-boot udevd exec-failure and console-keymap checks. Measurements: NAR per step for all four candidates; raw disk measured at baseline and final only (auto-sized ext4 makes per-step raw rounding-dominated). Final raw/NAR: nixos-real 395,313,152/223,826,800 (-24,117,248/-9,426,016), musl 316,669,952/166,925,312 (-23,068,672/-8,260,304); initrdless 382,730,240/212,585,376 (-25,165,824/-9,062,160), musl 306,184,192/156,879,776 (-22,020,096/-7,603,472). Gates at final state: 4 offline 3-boot + 4 online 5-boot (default and musl) pass, 0 CHECKFAIL; logs in /tmp/nr-batch2-scratch/gate-*.log. Records: hyp D-73654f2b (measurements), D-d6e129e2 (gates).
<!-- SECTION:NOTES:END -->
