# BusyBox appliance with Nix 2.28.3

This is the [busybox-activation](../busybox-activation/) image with the Nix 2.28.3 CLI added. The 57-path runtime closure of the CLI is registered in a local SQLite database at boot. A writable tmpfs overlay over the compressed store holds new packages, profiles and database changes until shutdown. Builds run single-user as root with the sandbox disabled. The image includes no nixpkgs sources and no remote cache is configured. The rebuilt disk is 33,140,736 bytes (31.605 MiB), the same size as the original.

The Nix closure comes from the official `nix-2.28.3-x86_64-linux.tar.xz` binary installer, fetched by hash in `source/fetch-nix.nix`. `source/closure.py` takes the closure of the CLI and its registration from the installer's `.reginfo`. The build fails if that closure differs from `source/closure`.

## Build and test

```sh
just build    # or: nix-build      -> ./result is the disk image
just check    # QEMU (TCG), 128 MiB: nix eval, offline build, verify, profile install
just run      # interactive serial console
```

Inside the guest:

```sh
nix build --offline --impure -f /root/demo.nix
./result/bin/hello
```

## Files

| File | Role |
|---|---|
| `default.nix` | Projects the store, adds the Nix closure, builds initramfs, kernel and disk; `.check` boots it |
| `source/init` | Stage-1 init; stage 2 adds the store overlay, `nix.conf` and `nix-store --load-db` |
| `source/fetch-nix.nix`, `source/closure.py`, `source/closure` | Installer pin, closure/registration extraction, expected closure |
| `source/demo.nix`, `source/probe` | Guest derivation and the test commands |
| `source/project.py`, `experiment.nix`, `toplevel.txt` | NixOS store projection shared with busybox-activation |
| `kernel.nix`, `kernel.config`, `isolinux.cfg`, `pin.nix` | Kernel, bootloader configuration and nixpkgs pin |
| `check.py`, `boot-128.log` | Boot probe and an example serial log |
