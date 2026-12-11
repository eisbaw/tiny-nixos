---
id: X-6ebbe215-347a-49ae-b2ac-bd287f22cc8f
title: Replace both util-linux provider paths and run the full online VM gate
tags: []
archived: false
created_at: 2026-12-11T06:58:07.409631046+00:00
updated_at: 2026-12-11T07:15:27.936074806+00:00
kind: experiment
hypothesis: H-c65efd5c-98cd-4f36-ac9e-cf2594d59c1e
targets:
- id: H-c65efd5c-98cd-4f36-ac9e-cf2594d59c1e
  revision: fdff2520033391fda2096b0518f4ab41dcbea4e59bda2ed7a1789a2a473cc9b0
  title: Unifying both systemd manager and generator paths with the existing util-linux provider can eliminate the duplicate bin output
  body: |-
    {
      "id": "H-c65efd5c-98cd-4f36-ac9e-cf2594d59c1e",
      "title": "Unifying both systemd manager and generator paths with the existing util-linux provider can eliminate the duplicate bin output",
      "body": "The manager-only experiment is falsified: generator-environment.json has a separate provider edge. Override both managerEnvironment.PATH and generatorPath while retaining config.system.fsPackages and the conditional SSH server package. Do not alias library or bootstrap packages. Test the offline and online five-boot gates and verify the minimal bin output is absent. Expected saving about 9,128,304 NAR bytes is an estimate, not a win.",
      "tags": [
        "nixos-real",
        "size",
        "util-provider"
      ],
      "archived": false,
      "created_at": "2026-12-11T06:58:07.175326381+00:00",
      "updated_at": "2026-12-11T06:58:07.175329878+00:00",
      "kind": "hypothesis",
      "scope": "nixos-real after the 479 MiB wrapper checkpoint; preserve filesystem tools, configured sshd generator entry, networking, shells, builds and persistent generations",
      "assumptions": "",
      "lifecycle": "draft",
      "untestable_reason": ""
    }
status: completed
---
Use an isolated copy of the real-NixOS variant. Preserve fsPackages and conditional sshd. Record NAR and raw sizes, inspect provider referrers, test pure/default shells and C compilation, non-root sandbox build, switching, rollback and reboot into a local rebuild.