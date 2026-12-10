---
id: TASK-12
title: systemd-slim-nix variant
status: Done
assignee: []
created_date: '2026-12-09T22:32:00Z'
updated_date: '2026-12-10T00:09:00Z'
labels: []
dependencies:
  - TASK-9
ordinal: 12000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
systemd-slim plus slim Nix closure. Toplevel stays unchanged (store manifest depends on it): early-init mounts a writable overlay over /nix/store and writes nix-daemon.socket/.service into /run/systemd/system; service setup registers the closure and adds nixbld users.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 nix build produces disk; size recorded
- [x] #2 Daemon probe passes; original systemd-slim checks still pass
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
30,711,808 bytes (29.289 MiB). Needs 256 MiB guest RAM (160 thrashes squashfs page cache: probe 1m51s; 192: 35s; 256: 8s under KVM). userborn bind-mounts passwd/group ro: setup lifts and restores binds to add nixbld1-4. project-nix must follow symlinks whose link already exists (libstdc++ target was pruned).
<!-- SECTION:NOTES:END -->
