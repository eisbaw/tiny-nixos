---
id: E-5139ee06-cc1e-4e0c-a910-dad7fbbe8e8e
title: Minimal util-linux reduces the raw VM from 624,951,296 to 602,931,200 B
tags: []
archived: false
created_at: 2026-12-10T20:56:28.964363585+00:00
updated_at: 2026-12-10T20:56:28.964373359+00:00
kind: evidence
source: /tmp/nr-util/nixos.img; /tmp/nr-util-build.log; /tmp/nr-run.log
locator: ''
observed_at: 2026-12-10T20:56:28.953793761+00:00
---
Global minimal util-linux plus disabled login lastlog: closure 345,660,104 B. Raw reduction 22,020,096 B. The three-boot check passes switch, boot generation 2, rollback, boot generation 1, store integrity and sandboxed nobody build; the offline nix-shell --pure smoke test passes as well. This preserves the real system profile and full store paths.