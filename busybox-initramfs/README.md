# BusyBox PID 1 from the initramfs

The x86-64 BIOS disk boots Linux 6.18.66 into an initramfs whose static musl BusyBox 1.37.0 is PID 1. It has no NixOS activation and no Nix store. BusyBox init respawns a passwordless root shell on ttyS0, and all state lives in RAM. The rebuilt disk is 4,194,304 bytes (4.000 MiB), the same size as the original.

## Build and test

```sh
just build    # or: nix-build      -> ./result is the disk image
just check    # QEMU (TCG), 32 MiB: root UID, BusyBox PID 1, shell respawn, poweroff
just run      # interactive serial console
```

## Files

| File | Role |
|---|---|
| `default.nix` | Builds initramfs, kernel and ISO-hybrid disk; `.check` attribute boots it |
| `source/initramfs-init`, `source/console` | PID 1 setup script and respawned shell |
| `kernel.nix`, `kernel.config`, `isolinux.cfg`, `pin.nix` | Kernel, bootloader configuration and nixpkgs pin |
| `check.py`, `boot.log` | Boot probe (`--initramfs-only`) and an example serial log |

The initrd is compressed with a 1 MiB XZ dictionary. With the default `-9e` dictionary, the kernel runs out of memory decompressing it in a 32 MiB guest.
