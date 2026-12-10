---
id: TASK-17
title: 'nixos-real: minimal real NixOS with nixos-rebuild switch and generations'
status: In Progress
assignee: []
created_date: '2026-12-10T13:58:00Z'
updated_date: '2026-12-10T19:55:00Z'
labels: []
dependencies: []
ordinal: 33000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
A new variant that is a genuine NixOS install, not a projected/pruned store: built by NixOS's own make-disk-image, persistent ext4 root, bootloader with generations, nixos-rebuild. Measure the image size and what a rebuild/generation costs, then make it as small as possible while it stays real.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Unmodified NixOS toplevel (pkgs.nixos eval) on a persistent writable ext4 root; nix-store --verify --check-contents passes
- [ ] #2 nixos-rebuild switch to a second generation works in the VM, survives reboot, and the bootloader lists both generations
- [ ] #3 nixos-rebuild switch --rollback returns to generation 1, also after reboot
- [ ] #4 Sandboxed nix-daemon build by an unprivileged user works
- [ ] #5 Automated check derivation (QEMU) covers the above; image size and per-generation cost measured and documented
- [ ] #6 Wired into flake.nix packages/checks, root justfile and README
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Current glibc working checkpoint: static Nix copied from nix-tiny (with daemon units/tmpfiles), no OpenSSH client, systemdMinimal feature set plus PAM/logind/vconsole/hwdb/qrencode/kmod required by NixOS. Image 624,951,296 B, closure 365,219,968 B. Three boot test passes switch --store-path, reboot gen2, rollback, reboot gen1, sandboxed nobody build and store integrity. Real musl/full-strip build launched using eval-config (pkgs.nixos ignores hostPlatform because pkgs is fixed); derivation /nix/store/65v3ba2kpk8frfq0d3vana74r805mgxn-nixos-system-nixos-26.05.15577.02c2b5b48355.drv, log /tmp/nr-musl-build.log.
<!-- SECTION:NOTES:END -->
