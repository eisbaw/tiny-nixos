---
id: E-2ba35ade-eda5-485e-b1bd-0ed15e38c2e7
title: Four-model panel finished in explicitly approved three-report mode; nine corrected untested candidates recorded
tags: []
data:
- D-3071dec3-044d-4885-9c97-c515a6a0f2c3
- D-91983003-87b2-46dc-8b75-fac83f467b91
- D-e963d47d-bebc-4dd1-8559-ad230aaa3a3e
- D-cf20d93a-e00f-436d-b482-5d95af021764
archived: false
created_at: 2026-12-11T10:40:35.207567309+00:00
updated_at: 2026-12-11T10:40:35.207576094+00:00
kind: evidence
source: Workflow a13c885f-1d0d-419f-9763-551971e23ad6; user panel-recovery decision; parent read-only source/NAR audit
locator: ''
observed_at: 2026-12-11T10:40:35.192020659+00:00
---
Requested roster: Astra, Gemini, GLM 5.3 and Opus 5.5, all fresh-context, read-only reviewers. Workflow a13c885f-1d0d-419f-9763-551971e23ad6. Astra/Opus/GLM completed; Gemini timed out at 1,800,000 ms with no requested report and no tracked edits. No retry or model substitution. The operator explicitly selected use of the three completed reports. GLM's full structured report came from workflow.value, not its short Markdown output. Three JSON reports and the timeout record are captured as immutable data.

Recommendation: test metadata-only man-output selection first (two independent recommendations, direct opportunity bounded by 1,448,912 NAR bytes), then PAM's unused pam_userdb edge and the current no-module NSS proxy. Evaluate timezone and console data narrowly; terminal/timezone/headless restrictions remain owner decisions. The coordinated C++ census improves the known per-owner plan, while declarative glibc grafting is only a high-risk alternative prototype and is documented upstream as short-term.

Accepted with corrections: explicit output-selection metadata could remove the reason for man-output extraDependencies without changing runtime drv identities; PAM module removal must preserve password success/failure paths; nscd removal requires actual NSS/DNS auditing. kbd data pruning is preferable to simply disabling console. Terminfo and zone subsets must have declared supported behavior.

Rejected/refined claims: console.enable=false alone removes NixOS serial-getty config (getty.nix:136). Parent measured total tzdata=2,129,904 B, kbd=2,833,936 B and ncurses=3,870,560 B, so larger NAR-saving estimates cannot be correct. Raw savings may be larger due to small-file auto-sizing, but are unmeasured. PAM's db4=3,702,312 B and iproute2's db5=4,375,488 B are distinct, not one package. gcc-lib=10,317,392 B, not a 3-6 MB guess; multiple owners remain. nixos-init is C++ and cannot be treated as a Rust binary. No automatic claim that runtime replacement avoids all old glibc/embedded initrd references.

No second advisor pass: remaining differences are resolved by current source/size facts or require implementation tests/owner choices, not another vote. Confidence medium; no candidate is a measured size win. Before adopting any, compare NAR/raw/online working set and pass the five-boot shell/C-build/sandbox/switch/rollback/reboot gate. Root compression, hidden sidecars, weakened tests and edits to registered paths remain forbidden.
