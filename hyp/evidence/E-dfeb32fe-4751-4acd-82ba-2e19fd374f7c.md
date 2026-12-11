---
id: E-dfeb32fe-4751-4acd-82ba-2e19fd374f7c
title: Removing build-only header propagation shrinks the raw VM to 502,267,904 B; all wrapper binaries are unchanged
tags: []
archived: false
created_at: 2026-12-11T06:49:41.458221880+00:00
updated_at: 2026-12-11T06:49:41.458228222+00:00
kind: evidence
source: /tmp/nr-wrapper-disk/nixos.img; /tmp/nr-top-wrapper; /tmp/nr-wrapper-build.log; /tmp/nr-online-wrapper.log; parent wrapper checksum comparison
locator: ''
observed_at: 2026-12-11T06:49:41.446270009+00:00
---
The uncompressed closure is 274,456,544 B, down 7,326,856 B from 281,783,400. Raw ext4 is 18,874,368 B smaller than 521,142,272. No linux-headers path remains in the runtime closure. Parent SHA-256 comparison found all 10 old/new wrapper binaries identical. Offline three-boot and online five-boot gates pass: pure shell, nix-shell -p hello, a compiled C program inside that shell, sandboxed nobody build, switching, rollback, local rebuild and reboot into the locally built generation. Only metadata is filtered after fixup; security C source, permissions and activation logic are unchanged. No tests disabled.