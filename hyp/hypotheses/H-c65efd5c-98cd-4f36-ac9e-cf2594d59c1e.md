---
id: H-c65efd5c-98cd-4f36-ac9e-cf2594d59c1e
title: Unifying both systemd manager and generator paths with the existing util-linux provider can eliminate the duplicate bin output
tags:
- nixos-real
- size
- util-provider
archived: false
created_at: 2026-12-11T06:58:07.175326381+00:00
updated_at: 2026-12-11T07:09:40.081126502+00:00
kind: hypothesis
scope: nixos-real after the 479 MiB wrapper checkpoint; preserve filesystem tools, configured sshd generator entry, networking, shells, builds and persistent generations
assumptions: ''
lifecycle: closed
untestable_reason: ''
---
The manager-only experiment is falsified: generator-environment.json has a separate provider edge. Override both managerEnvironment.PATH and generatorPath while retaining config.system.fsPackages and the conditional SSH server package. Do not alias library or bootstrap packages. Test the offline and online five-boot gates and verify the minimal bin output is absent. Expected saving about 9,128,304 NAR bytes is an estimate, not a win.