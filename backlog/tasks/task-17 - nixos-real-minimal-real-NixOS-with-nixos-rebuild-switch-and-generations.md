---
id: TASK-17
title: 'nixos-real: minimal real NixOS with nixos-rebuild switch and generations'
status: In Progress
assignee: []
created_date: '2026-12-10T13:58:00Z'
updated_date: '2026-12-11T07:12:00Z'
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
- [x] #1 Unmodified NixOS toplevel (pkgs.nixos eval) on a persistent writable ext4 root; nix-store --verify --check-contents passes
- [x] #2 nixos-rebuild switch to a second generation works in the VM, survives reboot, and the bootloader lists both generations
- [x] #3 nixos-rebuild switch --rollback returns to generation 1, also after reboot
- [x] #4 Sandboxed nix-daemon build by an unprivileged user works
- [x] #5 Automated check derivation (QEMU) covers the above; image size and per-generation cost measured and documented
- [x] #6 Wired into flake.nix packages/checks, root justfile and README
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
The complete real-NixOS baseline is verified at 521,142,272 B raw / 281,783,400 B NAR. Exact pushed image derivation matches the tested snapshot. Offline boots verify store integrity, unprivileged sandbox build, pure nix-shell, switch, new-generation boot and rollback. Online five-boot check also installs the pinned channel, runs ordinary nix-shell -p hello, rebuilds edited configuration and boots generation 3 (NIXOS_REAL_OK). Example generation adds 11 paths / 1,004,992 NAR bytes. Online sources/tools add 1,276,092,416 used disk bytes; this is separately documented. Flake and just modules are wired and checkpoint flake evaluation verified. Baseline ACs are complete; task stays In Progress for the user-authorized size exploration tracked in hyp. IProute2/SQLite-input patch is parked in stash after a transitive GHC disk-space failure. Next active experiment: remove only leaked linux-headers-static propagation from unchanged security wrappers. Musl is still unverified, not a claimed win.

New verified checkpoint: wrapper-header propagation removed, raw 502,267,904 B (479 MiB), NAR 274,456,544 B. All ten wrapper binaries SHA-256-identical. Offline and online gates pass, including C compilation in nix-shell. Source/toolchain added disk use measured separately. Next candidate under test in isolated /tmp/nr-manager-variant: reuse the existing util-linux provider in systemd manager PATH.

Refined util-linux provider experiment passes: both manager and generator PATHs must be changed. Manager-only attempt was falsified, with no size reduction. Successful two-PATH raw image 489,684,992 B (467 MiB), NAR 265,329,360 B; full five-boot online/C-build/generation gate passes. Root source and tested isolated source/derivation are identical. Continue remaining hyp experiments without claiming a global minimum.
<!-- SECTION:NOTES:END -->
