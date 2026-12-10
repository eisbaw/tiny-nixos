# BusyBox PID 1 with NixOS activation and nix-daemon

This is [busybox-activation](../busybox-activation/) with a projected Nix store, a writable store overlay, a mounted devpts and `nix-daemon` respawned by BusyBox init. The disk is 22,765,568 bytes (21.711 MiB) and is tested with 128 MiB of RAM. It replaces the single-user [busybox-with-nix](../busybox-with-nix/) design (31.605 MiB), which has no daemon and no sandbox.

`nix-daemon` runs as root with `sandbox = true` and `build-users-group = nixbld`, plus four build users. There are no substituters. The store is a tmpfs overlay over the read-only squashfs. The projected store paths are registered with hashes of their pruned contents, so `nix-store --verify --check-contents` holds. GC roots protect the running system and Nix.

`just check` boots the image twice. The first boot runs the base variant's probe. The second runs `check-nix.py`: the unprivileged `nobody` user builds a derivation through the daemon (`NIX_REMOTE=daemon`). That derivation fails unless it runs inside the sandbox. The probe then verifies store contents, collects garbage, verifies again and rebuilds.

## Files

| File | Role |
|---|---|
| `default.nix` | Projects system and Nix store, builds initramfs, kernel and disk; `.check` boots it twice |
| `source/nixos-init`, `source/project.py` | busybox-activation's init with the daemon additions, and its system store projection |
| `nix.nix` | Pinned Nix 2.34.9 (`nix-cli`): S3/AWS store disabled, Boost built without ICU |
| `source/project-nix.py` | Adds the Nix CLI, the sandbox shell, the libraries `ldd` resolves for them, and glibc nss_files/nss_dns |
| `source/register.py` | Writes the `--load-db` registration with NAR hashes of the projected (pruned) paths |
| `source/nix-setup` | Runs before the daemon: `nix.conf`, `nixbld1..4` build users, store permissions, `--load-db`, GC roots |
| `source/nix-probe`, `source/nix-demo.nix`, `check-nix.py` | Daemon test run in the guest |
| `experiment.nix`, `toplevel.txt`, `kernel.nix`, `kernel.config`, `isolinux.cfg`, `pin.nix`, `check.py` | Same as busybox-activation |
