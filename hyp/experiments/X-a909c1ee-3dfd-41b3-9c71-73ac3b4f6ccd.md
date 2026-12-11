---
id: X-a909c1ee-3dfd-41b3-9c71-73ac3b4f6ccd
title: Test util-provider on the real NixOS VM
tags: []
archived: false
created_at: 2026-12-10T22:25:05.212835232+00:00
updated_at: 2026-12-11T06:58:06.951844024+00:00
kind: experiment
hypothesis: H-ec74f1f8-8d30-4307-b119-4996f9ec519a
targets:
- id: H-ec74f1f8-8d30-4307-b119-4996f9ec519a
  revision: d320ba1665edb0b4b7671ad03a767fce9e8b6e9308f8d79792de995910d38a2a
  title: Reusing the already-installed util-linux provider in systemd manager PATH can eliminate the second util-linux bin output without breaking NixOS
  body: |-
    {
      "id": "H-ec74f1f8-8d30-4307-b119-4996f9ec519a",
      "title": "Reusing the already-installed util-linux provider in systemd manager PATH can eliminate the second util-linux bin output without breaking NixOS",
      "body": "Change the manager environment PATH provider, preserving fsPackages and any configured sshd entries. Keep library/bootstrap providers unchanged; do not naively alias util-linuxMinimal to util-linux, which can create dependency cycles. Distinct from disabling util-linux features.\n\nAdvisor provenance (pass 1): af8c0483-ea94-4f6b-9b89-753b78b49df7. Final cross-exam is pending; these are proposals, not accepted implementations.",
      "tags": [
        "nixos-real",
        "size",
        "panel",
        "util-provider"
      ],
      "archived": false,
      "created_at": "2026-12-10T22:25:04.423412375+00:00",
      "updated_at": "2026-12-10T22:25:04.423420560+00:00",
      "kind": "hypothesis",
      "scope": "nixos-real, HEAD 2148f3b tested checkpoint: 521,142,272 B raw ext4 / 281,783,400 B uncompressed NAR closure. Compressed initrd allowed; no compressed root/store/download-size wins. Preserve shells, builds, networking, NixOS switching, boot generations, rollback and store integrity.",
      "assumptions": "",
      "lifecycle": "draft",
      "untestable_reason": ""
    }
status: completed
---
Change the manager environment PATH provider, preserving fsPackages and any configured sshd entries. Keep library/bootstrap providers unchanged; do not naively alias util-linuxMinimal to util-linux, which can create dependency cycles. Distinct from disabling util-linux features.

Record uncompressed NAR and raw image size separately; run the offline three-boot shell/build/switch/reboot/rollback check and the online nix-shell -p hello / local rebuild / new-generation reboot check. Verify NAR contents and repeat GC with generation roots intact. Record sources/toolchains and online working-set bytes separately.