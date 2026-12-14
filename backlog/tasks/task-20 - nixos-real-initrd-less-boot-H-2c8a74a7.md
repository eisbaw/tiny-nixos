---
id: TASK-20
title: 'nixos-real: initrd-less boot (H-2c8a74a7)'
status: Done
assignee: []
created_date: '2026-12-14T09:14:00Z'
updated_date: '2026-12-14T11:22:00Z'
labels: []
dependencies: []
ordinal: 38000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
High-risk, high-reward spike: boot nixos-real without an initramfs (kernel mounts the ext4 virtio root directly), removing the 11.4 MB initrd from the closure and each /boot generation copy. Must retain real-NixOS semantics: ordinary nix-shell -p, nixos-rebuild switch, generations menu, boot into new generations, rollback, password auth, sandboxed builds, clean ext4 journals.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Default and musl variants boot initrd-less with no INITRD lines in extlinux.conf and no initrd path in the closure
- [x] #2 The mutable /etc overlay (perlless) works from stage 2: /etc edits persist, activation runs, switch-to-configuration still swaps generations
- [x] #3 Offline three-boot gates pass on both variants (store verify, auth, sandboxed build, switch, rollback, clean-journal assertions)
- [x] #4 Online five-boot gates pass on at least the default variant (channel, nix-shell -p hello, C compile, nixos-rebuild switch, boot locally built generation); musl online strongly preferred
- [x] #5 Measured raw and NAR deltas recorded for both variants vs the 400 MiB / 324 MiB baselines; hyp/README/backlog updated; precise blockers reported if not achieved
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Implemented on branch nr-initrdless-mped (worktree /tmp/nr-initrdless-mped).

Design: boot.initrd.enable = false. The kernel (ext4, virtio-blk/pci, devtmpfs, loop, erofs, overlayfs built in) mounts root=/dev/vda1 rootfstype=ext4 and execs $toplevel/init, which top-level.nix makes the stock bash stage 2 when the initrd is off. Stage 2 remounts / rw, mounts /proc /sys /dev /run and runs activate; its etc snippet (etc.nix, the no-initrd/nixos-enter branch) mounts etc-metadata.erofs under /run/nixos-etc-metadata.XXXXXXXXXX and the /.rw-etc overlay on /etc before systemd. switch-to-configuration swaps it as before. No new unit was needed: the "re-home in stage 2" blocker is solved by the pin's own code path. boot.initrd.systemd.enable stays at the perlless default (inert: systemd/initrd.nix is mkIf boot.initrd.enable) because etc-activation.nix asserts it.
- extlinux builder: three --replace-fail substitutions so INITRD is written only when a generation has one (mixed old/new generations keep working).
- fileSystems."/".device = /dev/vda1, kernelParams root=/rootfstype= derived from it; assertion rejects /dev/disk/* while the initrd is off.
- Inert initrd options removed (compressor, includeDefaultModules, allowMissingModules, bsod suppressions).
- Gate strengthened (not weakened): root=/dev/vda1 on cmdline, no booted-system/initrd, no INITRD line (also for the guest-built generation), /etc overlay with /.rw-etc upperdir, /etc probe persists across two reboots.

Measured (vs c1230f4):
- default raw 419,430,400 -> 407,896,064 B (389 MiB); NAR 233,252,816 -> 221,647,536 B; 309 -> 308 paths (initrd -11,433,376; toplevel 198,096 -> 21,224; config/etc +4,968). /boot 15,077,376 -> 3,641,344 B; first-boot free 49,303,552 -> 62,844,928 B.
- musl raw 339,738,624 -> 328,204,288 B (313 MiB); NAR 175,185,616 -> 164,483,248 B; 304 -> 303 paths (initrd -10,523,440; toplevel 205,928 -> 21,984). /boot 14,168,064 -> 3,641,344 B; free 44,666,880 -> 56,053,760 B. ELF audit: 795 ELF, 0 glibc.
- Raw falls by 11 MiB, not ~22 MB: make-disk-image sizes the disk from store contents only; the removed /boot initrd copy becomes free space.

Gates (each run alone): offline default + musl NIXOS_REAL_OK; online default (46/9/8/1270/41 s) and musl (48/10/9/149/24 s) NIXOS_REAL_OK, exit 0. Logs: /tmp/nr-initrdless-mped-scratch/{offline-default.out,offline-musl.out,online-default.log,online-musl.log}; summary in hyp D-b7686668.
Own hard-poweroff observation (not gated): kernel replays the journal ('recovery complete', '1 orphan inode deleted'), system running, /etc edit kept.

Trade-offs / residual risk: no root fsck at boot any more (initrd ran systemd-fsck; now journal replay only). Root pinned to /dev/vda1 (first virtio disk); /proc/mounts shows /dev/root. hyp: E-2f02a7f7, assessment supported 0.85.

Parent independent verification on the merged branch: default and musl gen1 rebuilt (308/303 paths, NAR 221,647,536 / 164,483,248, no initrd path in either closure), and both five-boot online gates re-run fresh and passed (all 10 boots OK, NIXOS_REAL_OK, EXIT=0; logs /tmp/nr20-verify-online-default.log and /tmp/nr20-verify-online-musl.log). Design reviewed: stock bash stage-2 non-initrd activation path (the nixos-enter one) mounts the /etc overlay; 3-line extlinux builder patch emits INITRD only when a generation has one; root=/dev/vda1 with an assertion rejecting /dev/disk/* paths; gate assertions only added, never weakened. Hard-poweroff journal-replay behavior documented by MPED as its own test outside the gate.

Per operator decision, the initrd-less work moved to its own self-contained variant folder nixos-real-initrdless/ (same tested derivations, offline gate re-run after the move: NIXOS_REAL_OK); nixos-real/ was reverted to the pushed 8d7fe9b state (initrd-based 400 MiB/324 MiB candidates) so it remains exactly as on GitHub. New README table row and section; flake and root justfile wired. No history rewrite was needed or performed.
<!-- SECTION:NOTES:END -->
