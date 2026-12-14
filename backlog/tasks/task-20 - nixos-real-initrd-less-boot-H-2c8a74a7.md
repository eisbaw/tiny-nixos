---
id: TASK-20
title: 'nixos-real: initrd-less boot (H-2c8a74a7)'
status: In Progress
assignee: []
created_date: '2026-12-14T09:14:00Z'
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
- [ ] #1 Default and musl variants boot initrd-less with no INITRD lines in extlinux.conf and no initrd path in the closure
- [ ] #2 The mutable /etc overlay (perlless) works from stage 2: /etc edits persist, activation runs, switch-to-configuration still swaps generations
- [ ] #3 Offline three-boot gates pass on both variants (store verify, auth, sandboxed build, switch, rollback, clean-journal assertions)
- [ ] #4 Online five-boot gates pass on at least the default variant (channel, nix-shell -p hello, C compile, nixos-rebuild switch, boot locally built generation); musl online strongly preferred
- [ ] #5 Measured raw and NAR deltas recorded for both variants vs the 400 MiB / 324 MiB baselines; hyp/README/backlog updated; precise blockers reported if not achieved
<!-- AC:END -->
