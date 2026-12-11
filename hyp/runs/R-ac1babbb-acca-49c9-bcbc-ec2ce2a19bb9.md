---
id: R-ac1babbb-acca-49c9-bcbc-ec2ce2a19bb9
title: 'After libcap withGo=false: 370,147,328 B raw, 185,742,760 B NAR; all gates pass'
tags: []
data:
- D-539c39e5-6390-49a7-92fa-910a917d1ea7
archived: false
created_at: 2026-12-11T17:45:47.561423989+00:00
updated_at: 2026-12-11T17:45:47.561517287+00:00
kind: run
experiment: X-0e752e8f-d26d-49d6-b1e5-663531791069
plan:
  id: X-0e752e8f-d26d-49d6-b1e5-663531791069
  revision: 7f5da38ea8a1a6c3e7e38fb1390480f556c7f2e705cc8befe12e50295d660736
  title: 'TASK-17.2: build the musl candidate on the dependency-reduced config, run the parent glibc ELF audit and the offline and five-boot online gates'
  body: |-
    ---
    id: X-0e752e8f-d26d-49d6-b1e5-663531791069
    title: 'TASK-17.2: build the musl candidate on the dependency-reduced config, run the parent glibc ELF audit and the offline and five-boot online gates'
    tags: []
    archived: false
    created_at: 2026-12-11T17:18:41.273566796+00:00
    updated_at: 2026-12-11T17:18:54.201037839+00:00
    kind: experiment
    hypothesis: H-e517804e-02d0-4f12-9aa5-746c2eb458fe
    targets:
    - id: H-e517804e-02d0-4f12-9aa5-746c2eb458fe
      revision: 2890c3d90ffc679a138f25244454e847567990dd0d249e8553cfcd3d66390ae5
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
          "updated_at": "2026-12-11T07:15:28.272725150+00:00",
          "kind": "hypothesis",
          "scope": "nixos-real, pinned NixOS 26.05 / Linux 6.18.66, x86-64 BIOS VM. Measure uncompressed NAR closure and raw writable ext4 disk, not ISO/download size. Compressed initrd is explicitly allowed. Preserve networking, nix-daemon sandboxing, nixos-rebuild switch, persistent generations, boot menu and rollback; store paths must verify.",
          "assumptions": "",
          "lifecycle": "paused",
          "untestable_reason": ""
        }
    status: completed
    ---
    nix-build --arg musl true -A gen1.config.system.build.toplevel; python3 /tmp/nr-mped-audit-glibc.py; nix-build --arg musl true -A check; NIXOS_REAL_MUSL=true bash nixos-real/check-online.sh. Measure raw image and NAR closure; compare with the default.
outcome: observed
evidence:
- E-00ac7cc2-a75a-4953-94c6-32252bbb0e18
---
