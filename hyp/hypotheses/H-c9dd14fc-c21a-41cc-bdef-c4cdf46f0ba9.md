---
id: H-c9dd14fc-c21a-41cc-bdef-c4cdf46f0ba9
title: No p11-kit consumer exists; the trust-source etc entry can go
tags:
- nixos-real
- panel3
data:
- D-02a89c39-23d4-4b13-b62f-6b40e0eb4b94
- D-34cfeda3-a078-4a37-962d-9870c6004b6e
- D-e6f8623d-4ef1-4792-b7e8-3dc890a691b0
- D-669fbf1a-498b-4263-a84c-d970e91e89d4
archived: false
created_at: 2026-12-13T22:10:39.021607742+00:00
updated_at: 2026-12-13T22:10:39.021612430+00:00
kind: hypothesis
scope: ''
assumptions: ''
lifecycle: draft
untestable_reason: ''
---
Mechanism (Opus R8): environment.etc."ssl/trust-source".source = cacert.p11kit (ca.nix:115) pulls a 436,328 B NAR path; nothing in the closure links or runs p11-kit (path-info grep matches only this output). Static Nix and curl use the kept caBundle /etc/ssl/certs/ca-certificates.crt.