---
id: H-0cbcabcd-6420-47a1-b7bc-025ebe9ab55b
title: With a 4-line Nix patch that skips loopback setup when socket(AF_INET) returns EAFNOSUPPORT, the kernel can drop IPv4 (CONFIG_INET=n, about 176 KB of bzImage) while sandboxed builds still work
tags:
- size
- kernel
- nix
- patch
archived: false
created_at: 2026-12-10T07:07:11.723338379+00:00
updated_at: 2026-12-10T07:07:12.073612400+00:00
kind: hypothesis
scope: nix-tiny; Linux 6.18.66; Nix 2.34.9 linux-derivation-builder.cc
assumptions: ''
lifecycle: investigating
untestable_reason: ''
---
Trade-off: builders cannot use 127.0.0.1/TCP inside the sandbox (no IPv4 at all in the VM). AF_UNIX (daemon socket) stays.