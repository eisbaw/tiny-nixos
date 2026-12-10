---
id: TASK-15.12
title: 'nix-tiny: networking requirement (IP/TCP, virtio-net, DHCP, HTTPS for Nix)'
status: Done
assignee: []
created_date: '2026-12-10T07:56:00Z'
updated_date: '2026-12-10T08:21:00Z'
labels: []
dependencies: []
parent_task_id: TASK-15
ordinal: 27000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Requirement from user: kernel must have IP+TCP; VM gets virtio-net NIC, DHCP via BusyBox udhcpc, Nix's curl with TLS + CA bundle so https substituters/fetchurl work. Reverts the INET=n kernel and nix-no-inet.patch.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Offline check.py + check-nix.py still pass
- [x] #2 With QEMU user networking, the guest fetches https://cache.nixos.org/nix-cache-info via Nix
- [x] #3 Size delta recorded
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
6,998,016 B. Online test: DHCP lease, https prefetch, substitution of pkgsStatic.hello from cache.nixos.org verified.
<!-- SECTION:NOTES:END -->
