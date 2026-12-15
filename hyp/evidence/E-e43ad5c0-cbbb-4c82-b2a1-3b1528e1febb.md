---
id: E-e43ad5c0-cbbb-4c82-b2a1-3b1528e1febb
title: Dropping -J (Joliet) saves 0 bytes on both iso-tiny initrd (5,294,080 B) and squashfs (5,562,368 B) layouts
tags: []
archived: false
created_at: 2026-12-15T23:04:46.978956495+00:00
updated_at: 2026-12-15T23:04:46.978980812+00:00
kind: evidence
source: TASK-22.4 iso-tiny 8-way xorriso matrix
locator: ''
observed_at: 2026-12-15T23:04:46.898137788+00:00
---
Joliet's 4 blocks fit inside metadata blocks 23-32 that libisofs already leaves empty, so omitting -J changes total ISO size by exactly 0 B (< 10 KiB threshold).