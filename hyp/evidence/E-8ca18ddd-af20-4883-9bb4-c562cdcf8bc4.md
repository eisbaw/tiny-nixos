---
id: E-8ca18ddd-af20-4883-9bb4-c562cdcf8bc4
title: 'e2fsprogs forensic tools removed (0edd1b0): NAR -758,464 nixos-real default (bin + initrd), -596,792 initrdless; boot fsck, growth path (sfdisk/partx/resize2fs) pass'
tags: []
data:
- D-73654f2b-0292-4334-9abd-a00274311419
- D-c85f91f1-a2ea-4258-bcfe-eef5fa80ae1c
archived: false
created_at: 2026-12-14T18:16:00.848409877+00:00
updated_at: 2026-12-14T18:16:00.848420028+00:00
kind: evidence
source: git log nr-batch2-mped; /tmp/nr-batch2-scratch/measurements.txt; gates-summary.txt
locator: ''
observed_at: 2026-12-14T18:16:00.822255022+00:00
---
postFixup rm of debugfs e2image dumpe2fs e2mmpstatus e4defrag badblocks e4crypt e2undo filefrag logsave mklost+found (postInstall failed: tools are in sbin/ until fixup). Kept: e2fsck/fsck.ext*, mke2fs/mkfs.ext*, tune2fs/e2label, resize2fs, chattr/lsattr, e2freefrag; the nixos-real initrd has e2fsck and fsck.ext4. Online boot 4 grows the root with resize2fs on both defaults. Trade-off: mke2fs -c / e2fsck -c unavailable.