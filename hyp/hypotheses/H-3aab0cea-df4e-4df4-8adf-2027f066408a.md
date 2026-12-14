---
id: H-3aab0cea-df4e-4df4-8adf-2027f066408a
title: shadow's bin carries ~1.8 MB of account tools userborn never invokes; an allowlist keeps passwd/su/login/chsh/newgrp/newuidmap/newgidmap/nologin
tags:
- nixos-real
- panel4
data:
- D-d8c3c357-589e-4e3b-8f9e-01261d8cdfab
- D-6e736bc1-a19e-45f1-b484-69049aabfae9
- D-a14a3d60-5d6d-45fd-9c09-c7f5462e27b8
- D-1afb5819-609a-4ec3-a351-e8213b986d24
archived: false
created_at: 2026-12-14T06:30:43.043206960+00:00
updated_at: 2026-12-14T06:30:43.043212704+00:00
kind: hypothesis
scope: ''
assumptions: ''
lifecycle: draft
untestable_reason: ''
---
Kimi K4, measured: shadow-4.19.4 bin 2,647,042 B / 34 programs. Under userborn, useradd/usermod/userdel/groupadd/groupmod/groupdel/newusers/chpasswd/chgpasswd/pwconv/pwunconv/grpconv/grpunconv/pwck/grpck/chage/chfn/expiry/faillog/getsubids/gpasswd/vigr/vipw/logoutd/sg are never invoked by activation, units or wrappers (wrappers reference passwd/chsh/newgrp/newgidmap; -su output covers su; login+nologin needed for getty auth). Remove via overrideAttrs postInstall allowlist. Note: the online gate's GUEST rebuild uses userborn which may exec useradd-family tools at activation - the census must cover userborn's exec list before removal (verify userborn calls which binaries).