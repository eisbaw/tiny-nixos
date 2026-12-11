---
id: A-02eec8dd-a8ea-45be-89eb-df2f9839c653
title: 'Assessment: supported'
tags: []
archived: false
created_at: 2026-12-11T17:19:05.713707645+00:00
updated_at: 2026-12-11T17:19:05.713892355+00:00
kind: assessment
hypothesis: H-e517804e-02d0-4f12-9aa5-746c2eb458fe
judgment: supported
confidence: 0.85
evidence:
- E-e26a6b44-4fdb-4615-bbe8-1105f21a0d98
criterion: null
based_on: 0a7bf750ab135b1bd0eb53e4ed1b1aa233bc4710030d1b8bf5a4e7c5531b56b7
supersedes:
- A-d071d8ef-fc3f-40c0-896e-c095d4eee374
---
Musl alone (full strip split off) gives 390,070,272 B raw / 189,981,928 B NAR vs 451,936,256 / 245,053,288 for the default, passes the parent glibc ELF audit on root+initrd and every offline/online gate including auth. Remaining: experimental (not default), upstream caches lack its packages, a native tzdata copy leaks through musl libcap's Go captree.