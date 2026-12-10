---
id: H-7d85cabc-8e5b-4faf-bc4f-771e379cd67d
title: Explicitly aligning the development-shell package set with the chosen musl/minimal system can avoid reintroducing unintended glibc dependencies while preserving ordinary nix-shell use
tags:
- nixos-real
- size
- panel
- shell-package-set
data:
- D-1f4a819f-12f1-4de6-93b1-4dc3f665abd8
- D-7f0b21b7-4b55-47e8-98c4-abb87a18aadb
- D-428a742b-01ba-447b-845c-ca4e8e788b24
- D-753c22f2-e633-484a-b225-91eb6f2a0e36
archived: false
created_at: 2026-12-10T22:25:12.596382386+00:00
updated_at: 2026-12-10T22:28:18.520801492+00:00
kind: hypothesis
scope: 'nixos-real, HEAD 2148f3b tested checkpoint: 521,142,272 B raw ext4 / 281,783,400 B uncompressed NAR closure. Compressed initrd allowed; no compressed root/store/download-size wins. Preserve shells, builds, networking, NixOS switching, boot generations, rollback and store integrity.'
assumptions: ''
lifecycle: draft
untestable_reason: ''
---
Module overlays and hostPlatform do not automatically affect import <nixpkgs> in nix-shell -p. Inspect shell-selected stdenv and libc; decide on a consistent channel/overlay entry point if claiming musl everywhere. Preserve the normal shell interface and keep source/toolchain/online working-set accounting separate from installed-image size. A default raw-channel glibc import is not proof that a musl VM is impossible; it is a policy/test gap.

Advisor provenance (pass 1): af8c0483-ea94-4f6b-9b89-753b78b49df7,5e6afa65-86b4-4036-9ff2-a4701ec0548b. Both panel passes are complete; these remain unimplemented hypotheses.

Final panel refines the categorical musl rejection: raw-channel nix-shell imports need not inherit NixOS overlays, and glibc and musl loaders can coexist on one kernel. Preserve ordinary nix-shell semantics; inspect the selected stdenv/libc and separately test any explicitly musl-consistent import. Report baseline-relative source/toolchain/duplicate package costs. Neither the musl image nor the final online gate has passed yet.