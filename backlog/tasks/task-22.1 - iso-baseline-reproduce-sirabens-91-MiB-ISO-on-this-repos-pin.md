---
id: TASK-22.1
title: 'iso-baseline: reproduce siraben''s 91 MiB ISO on this repo''s pin'
status: Done
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-15T21:50:00Z'
labels: []
dependencies: []
references:
  - https://gist.github.com/siraben/a8fce9912891d85e1ec3cf74081ba4f6
parent_task_id: TASK-22
ordinal: 41000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
New folder iso-baseline/: siraben's gist config (iso-image.nix, slim systemd + util-linux + dbus overlays, xz squashfs/initrd, KERNEL_XZ, initrd module trim, no Nix/networking/switch) built against this repo's pinned nixpkgs (pin.nix, same tarball as the flake input) instead of 'import ../.'. Measure the ISO bytes, document deviations from the gist (pin, any options that differ in NixOS 26.05), and add a QEMU -cdrom serial boot test that asserts an autologin root shell and runs a small probe (systemctl is-system-running or equivalent, no failed units). This is the reference point every later ISO trick is measured against.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 iso-baseline/ builds standalone (nix-build in the folder) and via the flake (packages/checks.x86_64-linux.iso-baseline)
- [x] #2 QEMU boot test from -cdrom reaches the root shell on ttyS0 and passes its probe; just iso-baseline check works
- [x] #3 ISO size in bytes recorded in iso-baseline/README.md with the comparison to the gist's 91 MiB and any deviations explained
- [x] #4 Root justfile mod/variants, flake, README table updated
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Merged iso-baseline-mped (a5d9367, 6f46611, 9a5142c) to main. ISO: 95,490,048 B (91.066 MiB); toplevel closure: 218,661,000 B (208.5 MiB, 286 paths). Booted from QEMU -cdrom under TCG (124 s, is-system-running=running, 0 failed units). Needed two nixpkgs backports (getty without console.enable; empty /etc/machine-id on ro /etc) and programs.command-not-found.enable=false to block host-channel Perl impurity, all isolated in iso-baseline/pin-compat.nix. Verified nix build .#iso-baseline, .#checks.x86_64-linux.iso-baseline, and just iso-baseline size on merged main.
<!-- SECTION:NOTES:END -->
