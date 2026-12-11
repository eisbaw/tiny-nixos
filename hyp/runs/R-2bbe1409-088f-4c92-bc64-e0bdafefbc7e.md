---
id: R-2bbe1409-088f-4c92-bc64-e0bdafefbc7e
title: Musl build attempt ended without a bootable VM
tags: []
archived: false
created_at: 2026-12-11T07:15:28.170996750+00:00
updated_at: 2026-12-11T07:15:28.171072605+00:00
kind: run
experiment: X-21447cb4-87c3-4c61-8984-c86c941708d0
plan:
  id: X-21447cb4-87c3-4c61-8984-c86c941708d0
  revision: baebc22e8befe15eff27e20b3ef5782667b717f45862a3ffc88a4dd02a8304fc
  title: Build and measure musl against the working real-NixOS VM
  body: |-
    ---
    id: X-21447cb4-87c3-4c61-8984-c86c941708d0
    title: Build and measure musl against the working real-NixOS VM
    tags: []
    archived: false
    created_at: 2026-12-10T20:44:56.637431741+00:00
    updated_at: 2026-12-10T20:44:56.701432600+00:00
    kind: experiment
    hypothesis: H-e517804e-02d0-4f12-9aa5-746c2eb458fe
    targets:
    - id: H-e517804e-02d0-4f12-9aa5-746c2eb458fe
      revision: 0cd68b5307c0899558f0ab8a75f5f7b140e9fda2da1392f3841a7b18ecaca8d0
      title: Building the entire NixOS target package set against musl can shrink the real VM while keeping login, networking, switching and rollback
      body: |-
        {
          "id": "H-e517804e-02d0-4f12-9aa5-746c2eb458fe",
          "title": "Building the entire NixOS target package set against musl can shrink the real VM while keeping login, networking, switching and rollback",
          "body": "Use nixos/lib/eval-config.nix with buildPlatform x86_64-linux and hostPlatform x86_64-unknown-linux-musl. pkgs.nixos fixes the original package set: setting only its hostPlatform falsely appeared to work but still used a glibc stdenv. Keep native build tools separate from target packages; the static Nix already uses musl. Disable glibc NSS/nscd and empty system.nssModules. Take the setuid-wrapper unsecvars.h from the same native glibc source-only derivation to avoid building a cross-glibc toolchain. The currently launched build includes full stripping: a win cannot be attributed to musl alone without an ablation.",
          "tags": [
            "nixos-real",
            "size",
            "musl"
          ],
          "archived": false,
          "created_at": "2026-12-10T20:44:56.535952331+00:00",
          "updated_at": "2026-12-10T20:44:56.535957711+00:00",
          "kind": "hypothesis",
          "scope": "nixos-real, pinned NixOS 26.05 / Linux 6.18.66, x86-64 BIOS VM. Measure uncompressed NAR closure and raw writable ext4 disk, not ISO/download size. Compressed initrd is explicitly allowed. Preserve networking, nix-daemon sandboxing, nixos-rebuild switch, persistent generations, boot menu and rollback; store paths must verify.",
          "assumptions": "",
          "lifecycle": "draft",
          "untestable_reason": ""
        }
    status: running
    ---
    Use nixos/lib/eval-config.nix with buildPlatform x86_64-linux and hostPlatform x86_64-unknown-linux-musl. pkgs.nixos fixes the original package set: setting only its hostPlatform falsely appeared to work but still used a glibc stdenv. Keep native build tools separate from target packages; the static Nix already uses musl. Disable glibc NSS/nscd and empty system.nssModules. Take the setuid-wrapper unsecvars.h from the same native glibc source-only derivation to avoid building a cross-glibc toolchain. The currently launched build includes full stripping: a win cannot be attributed to musl alone without an ablation.

    Gate: record uncompressed closure bytes and raw ext4 bytes, then run nixos-real/check.py: store verification, unprivileged sandbox build, switch, generation menu, reboot into generation 2, rollback and reboot into 1. For a network-related change also test HTTPS substitution. A source from an ISO is only a lead, not evidence that the VM preserves these requirements.
outcome: failed
evidence:
- E-fb15d0a2-6411-48f9-a91e-43aafc88ffe9
---
