# NixOS with systemd (baseline)

The x86-64 BIOS disk boots Linux 6.18.66, NixOS 26.05 stage 2 and systemd 260.5 from a read-only SquashFS store. The store is the boot-traced file projection in `store-manifest.json.gz`, with no further optimization. The serial console logs in as root automatically. All writable state lives in RAM.

The original sources for this variant were lost. This folder reconstructs it from `../systemd-slim` by leaving out its four size-reduction steps. It omits the systemd consolidation, section stripping, PAM/NSS relinking and BusyBox applet reuse. The rebuilt disk is 26,501,120 bytes (25.273 MiB), the same size as the original measurement.

## Build and test

```sh
nix-build                          # ./result is the disk image
nix-build -E '(import ./. {}).check'  # boots it under QEMU (TCG) and probes login
```

Or use `just build` and `just check` from this folder.

## Files

| File | Role |
|---|---|
| `pin.nix` | Pinned NixOS 26.05 nixexprs tarball |
| `experiment.nix` | NixOS configuration; evaluates to the toplevel in `toplevel.txt` |
| `store-manifest.json.gz`, `restore.py`, `vm-hwdb.bin` | Boot-traced store projection, copied out of the toplevel closure |
| `kernel.nix`, `kernel.config` | Kernel with everything built in |
| `early-init`, `isolinux.cfg` | BusyBox stage-1 init and bootloader configuration |
| `check.py` | QEMU serial-console probe for root login, systemd PID 1 and `multi-user.target` |
