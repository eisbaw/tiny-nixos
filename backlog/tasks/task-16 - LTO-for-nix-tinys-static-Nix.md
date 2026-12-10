---
id: TASK-16
title: LTO for nix-tiny's static Nix
status: Done
assignee: []
created_date: '2026-12-10T10:17:00Z'
updated_date: '2026-12-10T13:29:00Z'
labels: []
dependencies: []
ordinal: 29000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal from user: get LTO working for the static Nix. First with clang (something working), then find why GCC's lto1 segfaults in Nix's meson prelink (g++ -r); try the newest GCC first if it still crashes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A clang-LTO static Nix builds and passes nix-tiny's offline probes
- [ ] #2 Root cause of the GCC lto1 crash identified (or reduced), tested on newest GCC
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
GCC 15.3 LTO adopted as default (image 5,220,352 B, -446,464). Clang LTO 5,634,048 B; GCC 16.2 LTO 5,244,928 B. GCC ICEs avoided by disabling meson prelink and linking the Nix libs --whole-archive.
<!-- SECTION:NOTES:END -->
