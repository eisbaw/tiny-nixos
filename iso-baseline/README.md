# iso-baseline: siraben's smallest bootable NixOS ISO, on this repo's pin

An in-repo reproduction of siraben's [Smallest bootable NixOS ISO](https://gist.github.com/siraben/a8fce9912891d85e1ec3cf74081ba4f6) (gist revision `86f99eba`, 2026-08-17). That gist continues natkr's [NixOS but smol](https://natkr.com/2026-06-19-nixos-but-smol/). It is a hybrid BIOS ISO (isolinux El Torito, also bootable as a disk) built by the stock `iso-image.nix` module. It has an xz squashfs store, an xz initrd, a slim systemd, minimal util-linux and dbus overlays, an `XZ` kernel image and a perlless immutable `/etc`, and it boots to an autologin root shell. It has no Nix, no networking and no `switch-to-configuration`. This is the reference point that later ISO variants are measured against, so it deliberately adds none of this repo's other tricks (custom kernel, pruned store).

The ISO is **95,490,048 bytes (91.066 MiB)**, against the gist's **91 MiB**: the same size to within the gist's rounding. The booted toplevel closure (`nix path-info -S`) is 218,661,000 bytes (208.5 MiB) in 286 store paths. The gist quotes "≈232 MiB" for its closure, which was not reproduced and is not explained here. The largest paths are glibc (33.5 MiB), systemd 260.5 (33.4 MiB), the kernel (19.5 MiB), the initrd (10.9 MiB), the C++ runtime pulled in by `nixos-init` (9.8 MiB) and the two util-linux builds (8.7 MiB each).

## Run

```sh
just build    # or: nix-build         -> ./result is the .iso file
just check    # boots it from -cdrom under QEMU (TCG) and runs the serial-console probe
just run      # interactive serial console (Ctrl-A X quits)
```

`nix-build iso.nix -A isoImage` still works as in the gist and outputs the directory `iso/nixos.iso`. `default.nix` exposes the ISO file itself, like the other variants' `.img` files, with `check`, `config`, `toplevel` and `isoImage` as passthru attributes.

## Deviations from the gist

`iso.nix` is the gist's `iso.nix`, apart from three changes (`diff` it against the gist to see them):

1. **The pin.** `pkgs = import nixpkgs { inherit system; ... }` replaces `import ../. { ... }`. Here `nixpkgs` defaults to `pin.nix`, which is the same `nixos-26.05.15577.02c2b5b48355` nixexprs tarball as the flake input. The gist was built against siraben's nixpkgs checkout, an unrecorded summer-2026 master (`stateVersion = "26.05"`). The pin gives Linux 6.18.66, systemd 260.5 and glibc 2.42. `system` is passed explicitly because `builtins.currentSystem` is unavailable in pure flake evaluation.
2. **A file header** saying the above.
3. **`pkgs.nixos [ ./pin-compat.nix (<gist module>) ]`** instead of `pkgs.nixos (<gist module>)`. The gist's module body is unchanged.

`pin-compat.nix` holds every configuration change. Each item restores something the gist's nixpkgs does by itself; none is a new size trick:

| Change | Why | Without it on the pin |
|---|---|---|
| Backport nixpkgs `b9ce8900b0` "nixos/getty: do not conditionalize on console" (#480686, 2026-06-22) | The pinned getty module is wrapped in `mkIf config.console.enable`, and the gist sets `console.enable = false`. The backport evaluates the pinned module as if `console.enable` were true, which is exactly that upstream one-line change. | No getty unit exists. The ISO reaches multi-user.target and never prints a login prompt; the check fails with "No root shell on the serial console". |
| Backport nixpkgs `3eaafe4d48` + `86a665d5b6` (2026-06-26): an empty `/etc/machine-id` on an immutable `/etc` overlay | systemd needs a machine-id file to bind-mount the transient ID over when `/etc` is read-only. | systemd logs "System cannot boot: Missing /etc/machine-id and /etc/ is read-only". `dbus-broker-launch` fails (`sd_id128_get_machine`: ENOENT), and `dbus-broker.service` and `dbus.socket` end up failed, so the system is `degraded`. |
| `programs.command-not-found.enable = false` | Its default is `builtins.pathExists` of root's `nixos` channel `programs.sqlite`, evaluated on the build host. That makes the ISO depend on the machine that evaluates it. The gist's closure has no Perl, so its host had no channel. | On a host with a root channel (this repo's build host), `/etc/bashrc` pulls in command-not-found: Perl 5.42, DBI, DBD-SQLite and sqlite. That is +70,483,528 bytes (67.2 MiB) of closure, for 289,144,528 in total, and +16,805,888 bytes of ISO, for 112,295,936 bytes (107.094 MiB). This was measured on the first, getty-less build; the other two fixes cost only a few KiB. |

Kept as in the gist, and deliberately left alone:

- The `i18n.supportedLocales` deprecation warning at evaluation.
- `systemctl` is not on `PATH`. The gist forces `environment.systemPackages` to a filtered `corePackages`, which drops the systemd package NixOS normally adds. The check calls it as `/run/current-system/systemd/bin/systemctl`.
- The 10-second isolinux menu, which draws on the serial port (`SERIAL 0`) before the default entry boots.

The gist's `boottest.sh` (KVM, 2048 MiB, serial log plus screenshot after a fixed wait) is replaced by `check.py`, which is modelled on the other variants: TCG, 1024 MiB, `-cdrom` as the only drive and `-boot d`. The minimum RAM was not measured.

## Validation

`check.py` waits for `root@nixos:~]#` on ttyS0 (600 s bound) and then asserts:

- UID 0, with systemd as PID 1
- `/etc/os-release` is `nixos 26.05`
- `uname -r` is the configured kernel's version
- `/run/current-system` is the evaluated toplevel
- `/iso` is iso9660 and `/nix/.ro-store` is squashfs, so the system really booted from the CD
- `systemctl list-units --failed` is empty
- `systemctl is-system-running --wait` is `running`

It also prints a `version: Linux 6.18.66 NixOS 26.05 (Yarara)` line. Under TCG the probe passes about 2 minutes after QEMU starts.
