---
id: H-8722a365-06bc-4ff8-8cb8-cf9a4ce3fefa
title: A persistent real NixOS with static Nix and minimal systemd can provide switch, boot generations and rollback in less than 650 MB raw
tags:
- nixos
- size
- generations
archived: false
created_at: 2026-12-10T19:56:22.669313369+00:00
updated_at: 2026-12-10T20:44:55.709540217+00:00
kind: hypothesis
scope: nixos-real; full unmodified store paths on ext4, pinned NixOS 26.05, serial BIOS VM
assumptions: ''
lifecycle: investigating
untestable_reason: ''
---
nixos-real, pinned NixOS 26.05 / Linux 6.18.66, x86-64 BIOS VM. Measure uncompressed NAR closure and raw writable ext4 disk, not ISO/download size. Compressed initrd is explicitly allowed. Preserve networking, nix-daemon sandboxing, nixos-rebuild switch, persistent generations, boot menu and rollback; store paths must verify.

Tracker for TASK-17. A smaller uncompressed closure is the primary size signal; raw image size also includes ext4 blocks/inodes, free space and boot copies. Compression of the root/store or the downloadable image is not an optimization win. The gist is a source of candidate dependency trims, not a comparable result: it disables Nix, switching and networking and measures an ISO. Individual candidate hypotheses below separate tested results from untested possibilities. The current tested default remains glibc; the musl/full-strip experiment is not yet a working image.