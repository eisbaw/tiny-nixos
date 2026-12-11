---
id: X-9c0dd8be-9cc9-46d5-af5f-28bbed37460e
title: Test nss-proxy on the 467 MiB real NixOS VM
tags: []
archived: false
created_at: 2026-12-11T10:40:32.644401298+00:00
updated_at: 2026-12-11T10:40:32.644414319+00:00
kind: experiment
hypothesis: H-27b352e1-fd59-4e32-a0b8-dff074e15e28
targets:
- id: H-27b352e1-fd59-4e32-a0b8-dff074e15e28
  revision: dc310a2224bd4cb0d5eef6c5c5204a8f900250a4babe1b3805bf47035615936f
  title: Removing the NSS proxy when no external NSS modules are present can shrink this minimal VM without breaking identity or DNS lookup
  body: |-
    {
      "id": "H-27b352e1-fd59-4e32-a0b8-dff074e15e28",
      "title": "Removing the NSS proxy when no external NSS modules are present can shrink this minimal VM without breaking identity or DNS lookup",
      "body": "Verify actual libnss module presence and all nsswitch rules first. If none are used, set services.nscd.enable=false and system.nssModules=lib.mkForce []. Retain glibc built-in files/DNS behavior. Test passwd/group/nixbld resolution, su, localhost/own-hostname and remote DNS, and restore the proxy if external NSS modules return. Upstream discourages disabling it generally; do not extrapolate to arbitrary NixOS configurations.\n\nMeasure before/after NAR and raw disk independently, plus online source/tool working-set growth relative to this checkpoint. Run the full five-boot online check including shell/C compilation, sandboxed build, switch, rollback and locally rebuilt generation boot; verify contents and GC roots. Do not weaken tests or edit registered store paths.\n\nPanel provenance: opus,glm. Gemini timed out without a report; operator chose to use the three completed reports. All ideas remain unimplemented.",
      "tags": [
        "nixos-real",
        "size",
        "panel2",
        "nss-proxy"
      ],
      "data": [
        "D-cf20d93a-e00f-436d-b482-5d95af021764",
        "D-e963d47d-bebc-4dd1-8559-ad230aaa3a3e"
      ],
      "archived": false,
      "created_at": "2026-12-11T10:40:32.484946724+00:00",
      "updated_at": "2026-12-11T10:40:32.484951133+00:00",
      "kind": "hypothesis",
      "scope": "nixos-real, pushed HEAD aaa652a: 489,684,992 B raw ext4, 265,329,360 B uncompressed NAR closure. Preserve sandbox builds, ordinary/pure nix-shell, C compilation, declarative switch, persistent generations, boot/reboot, rollback, networking and valid store hashes. Compressed initrd and conventional bzImage allowed; no root/store compression or hidden external-storage savings.",
      "assumptions": "",
      "lifecycle": "draft",
      "untestable_reason": ""
    }
status: planned
---
Verify actual libnss module presence and all nsswitch rules first. If none are used, set services.nscd.enable=false and system.nssModules=lib.mkForce []. Retain glibc built-in files/DNS behavior. Test passwd/group/nixbld resolution, su, localhost/own-hostname and remote DNS, and restore the proxy if external NSS modules return. Upstream discourages disabling it generally; do not extrapolate to arbitrary NixOS configurations.

Measure before/after NAR and raw disk independently, plus online source/tool working-set growth relative to this checkpoint. Run the full five-boot online check including shell/C compilation, sandboxed build, switch, rollback and locally rebuilt generation boot; verify contents and GC roots. Do not weaken tests or edit registered store paths.