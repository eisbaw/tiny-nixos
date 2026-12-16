---
id: TASK-22
title: 'Bootable ISO variants: apply this repo''s tricks to the ISO format'
status: Done
assignee: []
created_date: '2026-12-15T13:38:00Z'
updated_date: '2026-12-16T00:23:00Z'
labels: []
dependencies: []
references:
  - https://gist.github.com/siraben/a8fce9912891d85e1ec3cf74081ba4f6
  - https://natkr.com/2026-06-19-nixos-but-smol/
ordinal: 40000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Add bootable hybrid ISO (El Torito, CD-ROM + USB/disk) variants alongside the raw disk images, so the repo can be compared ISO-to-ISO with natkr's 'NixOS but smol' (183 MiB) and siraben's 'smallest bootable NixOS ISO' (91 MiB). Start from a faithful in-repo baseline of the gist, then reapply this repo's tricks (custom kernel config, projected/pruned store, slim systemd, static musl Nix, minimal BusyBox) and price each one in bytes. Every ISO variant is a self-contained folder with its own pin, build, QEMU boot test (booting from -cdrom) and justfile module, like the existing variants. Ideas are tracked in hyp with tag 'iso'.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Each ISO variant boots under QEMU from -cdrom (TCG) in its own check and reaches its probe
- [x] #2 ISO sizes measured in bytes and recorded per step in the variant README and hyp
- [x] #3 Root README table, flake outputs, justfile and sizes.svg list the ISO variants
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
All four ISO variants completed, verified under TCG -cdrom, wired into flake/justfile/README/sizes.svg, and recorded in hyp: iso-baseline (91.066 MiB), iso-slim (18.609 MiB), iso-nix (21.754 MiB), iso-tiny (5.049 MiB).
<!-- SECTION:NOTES:END -->
