---
id: E-da4bb1db-94de-4837-8ddd-450ceaccef49
title: Final model-panel disposition for python-runtime
tags: []
data:
- D-1f4a819f-12f1-4de6-93b1-4dc3f665abd8
- D-7f0b21b7-4b55-47e8-98c4-abb87a18aadb
- D-428a742b-01ba-447b-845c-ca4e8e788b24
- D-753c22f2-e633-484a-b225-91eb6f2a0e36
archived: false
created_at: 2026-12-10T22:28:18.152517700+00:00
updated_at: 2026-12-10T22:28:18.152536281+00:00
kind: evidence
source: Model-panel workflows 47f5aa50-c511-4e5c-b30d-b2ee22cb7112 and a59a2c61-9a5d-480e-8567-4c098c7be8ea; captured advisor JSON reports
locator: ''
observed_at: 2026-12-10T22:28:18.130382003+00:00
---
Final panel prefers a LOCAL rebuild-interpreter reduction, not a global Python/stdenv override. python3Minimal already omits the top-level test directory. Parent measured ensurepip=1,829,002 apparent bytes. First omit unused test extension modules and the ensurepip wheel after the applicable package tests have run; --without-ensurepip alone may still install the module/wheel. Keep all encodings, including CJK, and importlib.resources in the first experiment. Conservative unmeasured range ~1-4 MiB; import-only pruning remains a separate higher-risk second experiment. Never use doCheck=false.