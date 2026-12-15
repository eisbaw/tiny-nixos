---
id: H-80180aca-2dcf-4e6e-abc5-55aefce1116e
title: Transferring nixos-real's closure trims (systemd file diet, wrapper header strip, single util-linux/coreutils, shadow/dbus trims, udev PATH) to an unprojected gist-style ISO saves at least 8 MiB of ISO
tags:
- iso
- panel-iso
archived: false
created_at: 2026-12-15T14:13:55.049842989+00:00
updated_at: 2026-12-15T14:13:55.049851773+00:00
kind: hypothesis
scope: ''
assumptions: ''
lifecycle: draft
untestable_reason: ''
---
Measures which nixos-real tricks carry over to the immutable ISO without store projection; gives an ISO-to-ISO number for the module-system-only path.

Applies to: iso-baseline (as a follow-on step) (TASK-22). Related: H-d314f204, H-be1f2028, H-c65efd5c, H-c06b6cf6, H-ddd69c2c, H-beef82e9, H-c112a0e4.

ISO idea panel (2026-12-15; GPT, GLM, Kimi, Grok, Gemini Argon), merged and de-duplicated by the parent. Source proposals:
- argon (~8–12 MiB on the xz-compressed ISO (~25–35 MiB uncompressed NAR)): Transferring nixos-real's closure trims (userborn.static=true or libstdc++-free init, wrapper header strip, single util-linux/coreutils, systemd file diet, shadow/dbus trims) to iso-baseline shrinks the unprojected NixOS ISO by ~15–22 MiB
  Comparing iso-baseline/iso.nix against nixos-real/configuration.nix reveals several measured repo tricks not yet in siraben's 91 MiB gist: (1) gcc-15.3.0-lib (10 MiB NAR, libstdc++.so.6) is still in the closure via gmp-with-cxx / zstd / db (verified via nix-store -q --referrers on systemd-slim's toplevel); (2) security.wrappers leaks pkgsStatic.linuxHeaders (7.33 MiB NAR) via propagated-build-inputs (H-be1f2028); (3) systemd.managerEnvironment.PATH and systemd.generatorPath retain a duplicate util-linux-minimal-bin alongside util-linux (H-c65efd5c); (4) coreutils-full in system-path is a separate build from bootstrap coreutils (H-c06b6cf6, 2.59 MiB NAR); (5) systemd's postInstall file diet (H-d314f204, 1.72 MiB NAR), pam_systemd_loadkey.so removal (H-684f833e), shadow without libbsd/tcb (H-ddd69c2c, 430 KiB NAR), dbus without libapparmor (H-beef82e9), services.nscd.enable=false with system.nssModules=[] (H-cf28b25f), environment.pathsToLink without /lib and /sbin (H-c35203ed), and services.udev.path=[pkgs.coreutils] (H-c112a0e4). Applied to iso-baseline before any store projection, these drop ~25–35 MiB of uncompressed NAR (~8–12 MiB of xz squashfs).