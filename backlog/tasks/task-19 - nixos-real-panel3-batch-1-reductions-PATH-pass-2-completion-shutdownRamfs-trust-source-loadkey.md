---
id: TASK-19
title: >-
  nixos-real: panel3 batch 1 reductions (PATH pass 2, completion, shutdownRamfs,
  trust-source, loadkey)
status: Done
assignee: []
created_date: '2026-12-14T00:02:00Z'
updated_date: '2026-12-14T00:02:00Z'
labels: []
dependencies: []
ordinal: 37000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Implement five low-risk panel3 hypotheses on nixos-real, verify with full offline and online gates on both variants, and measure.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Default raw 431->400 MiB, NAR -11.8 MB; musl raw 353->324 MiB, NAR -10.6 MB
- [x] #2 Offline three-boot gates pass on both variants with new clean-journal assertions
- [x] #3 Online five-boot gates pass on both variants: nix-shell -p hello, C compile, nixos-rebuild switch, boot locally built generation
- [x] #4 All five changes verified absent from both closures (forbidden-path scan NONE)
- [x] #5 ENOSPC first failure diagnosed and fixed via +8 GiB validation scratch (release image unchanged); one transient DNS rerun documented
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Both gates pass; default 419,430,400 B raw / 233,252,816 B NAR; musl 339,738,624 B raw / 175,185,616 B NAR. Five hypotheses supported.
<!-- SECTION:FINAL_SUMMARY:END -->
