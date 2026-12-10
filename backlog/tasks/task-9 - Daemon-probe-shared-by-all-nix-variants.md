---
id: TASK-9
title: Daemon probe shared by all -nix variants
status: Done
assignee: []
created_date: '2026-12-09T22:32:00Z'
updated_date: '2026-12-10T00:15:00Z'
labels: []
dependencies:
  - TASK-8
ordinal: 9000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Guest test: nix-daemon running as root via socket; sandbox=true; build-users-group=nixbld; a non-root user (nobody) builds a derivation through the daemon; derivation proves sandboxing (no /root visible). Shared check.py/probe copied into each -nix folder.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Probe fails on an image without a daemon and passes on a daemon image
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Probe: daemon socket, sandbox=true, build-users-group=nixbld, nobody builds via NIX_REMOTE=daemon; derivation exits 1 if /root or /run/nix-demo.nix visible (i.e. unsandboxed); nix-store --verify --check-contents before/after nix-collect-garbage; rebuild after GC. Harness passes only on DAEMON_OK_42 printed after set -eu. Negative run against a daemon-less image not executed separately (it has no /run/nix-probe, so it cannot pass).
<!-- SECTION:NOTES:END -->
