---
id: E-56206adb-bde2-4dcd-aad5-c9f0762deeed
title: pkgsStatic Nix 2.34.9 (cached on cache.nixos.org) is one 41,100,144 B ELF; strip --strip-all -> 35,590,472 B; xz -9e --x86 dict 1MiB -> 10,670,160 B. .text 26.6 MB. It embeds the sandbox shell and includes the AWS S3 store.
tags: []
archived: false
created_at: 2026-12-10T04:01:12.913763292+00:00
updated_at: 2026-12-10T04:01:12.913764847+00:00
kind: evidence
source: /nix/store/z6jji0hnr60sgwnhaq2l53gil8c4lwsv-nix-static-x86_64-unknown-linux-musl-2.34.9/bin/nix; strip; xz; size -A
locator: ''
observed_at: 2026-12-10
---
nm symbol-size attribution (approx, name-pattern based): nix 5.52 MiB, openssl 3.84, musl/__-prefixed 2.76, std 2.06, aws 0.97, archive+compressors 0.96, boost 0.89, libgit2 0.70, curl 0.60, sqlite 0.56, brotli 0.33, unattributed 7.63.