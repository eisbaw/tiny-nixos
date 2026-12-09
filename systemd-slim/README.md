# NixOS with a smaller systemd runtime

The supplied x86-64 QEMU disk is 19,746,816 bytes (18.832 MiB). It boots its own Linux 6.18.66 kernel and retains NixOS 26.05 stage 2, systemd 260.5, PAM login, Bash and a read-only SquashFS store. It uses 128 MiB of guest RAM in the supplied cold-boot test. All writable state is temporary. The serial console automatically logs in as root.

## Run

```sh
just build    # or: nix-build         -> ./result is the disk image
just check    # boots it under QEMU (TCG) and runs the login probe
just run      # interactive serial console
```

## Measurements

| Cumulative change | Disk MiB |
|---|---:|
| Previous boot-traced NixOS image | 25.273 |
| Consolidate same-release systemctl, libsystemd and libsystemd-shared | 22.961 |
| Remove section headers from the remaining systemd ELF files | 22.398 |
| Relink PAM and three glibc NSS modules and include the getent test tool | 19.395 |
| Reuse initramfs BusyBox after switch-root and share the base GNU Coreutils binary | 18.832 |

The four modules are pam_systemd, nss_systemd, nss_myhostname and nss_mymachines. They retain the original sources and symbol version scripts. The new objects dynamically link against the full build's existing private library. NSS modules retain NODELETE. All four public export sets were compared against the originals. The matched systemd revision and private library must move together. Systemd accounts for approximately 4.25 MiB compressed, down from 10.18 MiB, with shared filesystem fragments allocated in proportion to file length.

Stage 1 copies its existing static musl BusyBox into tmpfs before switching root. In stage 2, 86 applet names in the interactive Coreutils output resolve to this binary. The GNU multicall implementation already included for activation serves the other tools. BusyBox command flags can differ from GNU. The pinned machine profile has no on-device package installation or switching. Its Nix store is pruned at file granularity and cannot provide general whole-package integrity.

## Validation and sources

The automated test exercises serial login, UID 0, systemd as PID 1, kernel release, the system profile, multi-user.target, systemd's overall running state, a PAM session ID, and name lookups. The explicit per-module getent checks use the NSS search path from the deployment's nscd.service. Ordinary getent checks use the system configuration. Registered container lookup through nss_mymachines is outside this VM's workload.

`default.nix` is the sandboxed build. It checks that `experiment.nix` evaluates to `toplevel.txt` and restores the baseline file manifest from the toplevel closure. It then installs the relinked modules from `plugins.nix`, applies the BusyBox changes, builds the kernel (`kernel.nix`) and packages the disk. The rebuilt disk is 19,746,816 bytes, the same as the originally supplied disk. Its bytes differ because the kernel is compiled with the pinned gcc 15.3 and the timestamps differ.

SHA-256 of the originally supplied disk (not stored here) is `31ce5e5346dfe4c07390248e1c8a38299ef341d15c495ba0765550388b357ad1`.
