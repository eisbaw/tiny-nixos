---
id: TASK-17.2
title: 'nixos-real: remove glibc after dependency reduction'
status: Done
assignee: []
created_date: '2026-12-11T12:16:00Z'
updated_date: '2026-12-11T17:45:00Z'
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
- [x] #1 Per-tool glibc audit identifies real hard requirements vs incidental package references, with actionable replacements recorded in hyp
- [x] #2 A candidate target root and initrd contain no glibc runtime or glibc ELF interpreter/version requirements; native build-tool and later shell-package costs are reported separately
- [x] #3 Full five-boot online tests, sandboxed builds, C compilation, switching, rollback, new-generation reboot and store integrity pass on a retained candidate
- [x] #4 No required helpers, authentication, networking, generations or test checks are removed; failures are reduced and recorded rather than bypassed
- [x] #5 Measured commits/hyp/README and a durable handoff exist, or a precise named blocker preserves the last tested default without a false win
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Experimental glibc-free musl candidate (nix-build --arg musl true; NIXOS_REAL_MUSL=true check-online.sh), default unchanged (glibc, 451,936,256 B raw / 245,053,288 B NAR, offline + online 5-boot PASS at 3bb44c2).
Candidate: eval-config hostPlatform x86_64-unknown-linux-musl, stdenv musl-gcc, libc musl-1.2.5. 390,070,272 B raw (372 MiB), 189,981,928 B NAR, 315 paths. /tmp/nr-mped-audit-glibc.py exits 0 on gen1 and gen2 (0 glibc paths, 836 root + 121 initrd ELF, no GLIBC_/ld-linux). Offline 3-boot and online 5-boot PASS twice (335707f, 3bb44c2), incl. new su/passwd correct/wrong password tests (also pass on default), sandboxed non-root build, nix-shell, C compile, switch/rollback, local rebuild and reboot, nix-store --verify --check-contents.
Per-tool audit (hyp E-d4b6d18a, D-0383111b): nixos-rebuild Python + shell wrapper (native-bash shebang leak fixed via final.buildPackages.makeWrapper); switch-to-configuration Rust; nixos-init Rust (buildRustPackage, not C++); getent/glibc-bin/locales on activation PATH/LOCALE_ARCHIVE replaced by NetBSD getent/musl bin/none. No glibc-only API requirement found.
Fixes (musl.nix, target-only): strip adapter split off; syslinux toolchain names + CC_FOR_BUILD roles; dbus-broker test sockaddr casts; systemd programs get libsystemd-shared RUNPATH (musl dlopen); dropped full-Python/SQLite/perl build edges. configuration.nix: overlay applies only to target stages when cross (otherwise guest compiled native composefs, ENOSPC). check.py: auth tests; bounded route+DNS wait before channel (a default rerun hit DNS failure; preserved in /tmp/nr17-2-default-online-netfail.log).
Costs: online working set +1,225,732,096 B musl / +1,295,482,880 B default; ordinary nix-shell -p in the musl guest fetches the stock glibc SDK (49 paths, 405.6 MiB unpacked), disclosed, semantics unchanged.
Open: musl libcap Go captree references native tzdata (2,129,904 B duplicate; not ELF so audit misses it); candidate not promoted to default (packages not in upstream cache).

Follow-up at 61127d4: musl libcap withGo=false removed the native tzdata leak (captree). Candidate now 370,147,328 B raw (353 MiB) / 185,742,760 B NAR / 314 paths; audit (gen1+gen2), offline and five-boot online gates pass; online working set +1,231,052,800 B; first-boot free 56,827,904 B. Default unchanged.
<!-- SECTION:NOTES:END -->
