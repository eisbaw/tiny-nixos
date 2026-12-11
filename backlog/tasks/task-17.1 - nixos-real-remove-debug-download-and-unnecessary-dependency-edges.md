---
id: TASK-17.1
title: 'nixos-real: remove debug-download and unnecessary dependency edges'
status: Done
assignee: []
created_date: '2026-12-11T12:08:00Z'
updated_date: '2026-12-11T13:27:00Z'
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
- [x] #1 The debug-download HTTP/TLS stack is absent where exclusively retained by debuginfod, with an explicit runtime reference audit
- [x] #2 The full five-boot online test, including nix-shell C compilation, sandboxed builds, switching, rollback and locally built generation boot, passes on the retained checkpoint
- [x] #3 Image source stays pure Nix and unchanged installed store hashes verify; NAR/raw/online working-set measurements and hypothesis judgments are recorded
- [x] #4 A tested milestone commit and clean durable handoff exist before phase 2
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Implementation topology: one tightly coupled nixos-real package-graph/configuration/validation seam, executed as two serial milestones. A single manual worktree and one MPED writer at a time avoids overlapping configuration.nix/default.nix/musl.nix/tests ownership. Phase 2 consumes phase 1 tested commits; no parallel mutation or root-checkout edits. Parent reviews/integrates after durable handoff. Native tool package-set changes must not accidentally force a GHC/LLVM world rebuild.

Result (commits b3824f4, 5c93a81 on nixos-real-mped-ordered): NAR 265,329,360 -> 245,051,608 B; raw 489,684,992 -> 451,936,256 B (431 MiB). (1) elfutils enableDebuginfod=false scoped to iproute2/libbpf (plus the pinned package's missing pkg-config) removed exactly the modeled 12 HTTP/TLS paths, 16,547,000 B; no libdebuginfod; ip/tc NEED libbpf+libelf (H-55bbb139 supported). (2) dbus -Dapparmor=disabled: libapparmor 604,600 B (H-beef82e9). (3) systemd/dbus meta.outputsToInstall=[out], extraDependencies dropped: 1,448,912 B, systemd outPath unchanged, guest rebuild compiles neither (H-3120205d). (4) nscd off with empty nssModules (systemd lib has no libnss_*): 1,543,688 B (H-cf28b25f). Falsified/reverted: util-linux SQLite filter rebuilt GHC/clang/rustc via the global util-linux overlay (H-c58e3fb1). Not attempted: PAM userdb (H-716b7bab, needs auth tests). Gates at 5c93a81: offline check, flake check (same drv), debug-stack-absent and full five-boot online (904 s boot 4) pass. Online working set +1,295,450,112 B; first-boot df available 61,861,888 B (was 69,570,560). check.py gained ip/libbpf and getent probes.
<!-- SECTION:NOTES:END -->
