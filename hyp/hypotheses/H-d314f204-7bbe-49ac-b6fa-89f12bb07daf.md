---
id: H-d314f204-7bbe-49ac-b6fa-89f12bb07daf
title: A shipped-file diet of the slim systemd removes unused executables, daemons and the catalog (~1.5-2.2 MB NAR)
tags:
- nixos-real
- panel4
data:
- D-d8c3c357-589e-4e3b-8f9e-01261d8cdfab
- D-6e736bc1-a19e-45f1-b484-69049aabfae9
- D-a14a3d60-5d6d-45fd-9c09-c7f5462e27b8
- D-1afb5819-609a-4ec3-a351-e8213b986d24
archived: false
created_at: 2026-12-14T06:30:42.173631372+00:00
updated_at: 2026-12-14T18:16:00.747931809+00:00
kind: hypothesis
scope: ''
assumptions: ''
lifecycle: closed
untestable_reason: ''
---
Three advisors converge (K5, GLM systemd-file-diet, r2-gpt output-split variant). Measured in systemd-260.5 (24.6 MB NAR): unused bin tools ~0.9-1.35 MB (bootctl 148K shipped despite withBootloader=false, sysext+confext ~146K, dissect 100K, creds 72K, varlinkctl 68K, cgtop 52K, run 121K?, id128, socket-activate, delta, path, pty-forward, mount.ddi/mstack...), unused lib/systemd daemons ~0.54-0.6 MB (nsresourced+nsresourcework 217K, mountwork 76K, storagetm 67K, network-generator 58K built despite withNetworkd=false, report 46K, socket-proxyd 42K, ssh-proxy, factory-reset, validatefs), share/polkit-1 (withPolkit=false), share/mime, and lib/systemd/catalog 284,243 B (journalctl --catalog data). Keep systemctl/journalctl/udevadm/tmpfiles/logind/dbus helpers, systemd-notify, systemd-run, systemd-mount, fsck/sleep/vconsole/pstore daemons (units present). Mechanism: extend the proven postInstall override (same as pam_systemd_loadkey rm). Distinct from filed meson-minsize/LTO (compiler size).