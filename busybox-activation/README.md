# BusyBox PID 1 with NixOS activation

The x86-64 BIOS disk boots Linux 6.18.66 into a BusyBox initramfs. That initramfs mounts a read-only, projected NixOS 26.05 store. It runs the pinned system's original `prepare-root` and `activate` scripts, then switches root with BusyBox init as PID 1. A passwordless root shell respawns on ttyS0, and writable state lives in RAM. The rebuilt disk is 8,454,144 bytes (8.062 MiB), the same size as the original.

The store contains only the files this configuration and console need (`source/project.py`). Generated `/etc` entries for omitted packages may have dangling targets. The image implements neither systemd unit management nor generation switching. NixOS `prepare-root` calls `findmnt`, which pulls `libsystemd` and `libudev` into the store even though systemd is not PID 1.

## Build and test

```sh
just build    # or: nix-build      -> ./result is the disk image
just check    # QEMU (TCG), 64 MiB: release, store mount, activation outputs, respawn, poweroff
just run      # interactive serial console
```

## Files

| File | Role |
|---|---|
| `default.nix` | Projects the store, builds initramfs, kernel and disk; `.check` attribute boots it |
| `experiment.nix`, `toplevel.txt` | NixOS configuration and the toplevel it must evaluate to |
| `source/nixos-init`, `source/project.py` | Stage-1 init (with stage-2 `/start`) and the store projection |
| `kernel.nix`, `kernel.config`, `isolinux.cfg`, `pin.nix` | Kernel, bootloader configuration and nixpkgs pin |
| `check.py`, `boot.log` | Boot probe and an example serial log |
