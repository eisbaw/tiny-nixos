# BusyBox PID 1 with nix-daemon (no NixOS)

This is [busybox-initramfs](../busybox-initramfs/) with a second partition that holds only a projected Nix store. Stage 1 copies the initramfs payload into a mode-755 tmpfs and switches root to it, because the Nix sandbox cannot `pivot_root` away from the initramfs rootfs. It then mounts the store with a writable overlay. BusyBox init respawns the root shell and `nix-daemon`. The disk is 19,787,776 bytes (18.871 MiB) and is tested with 128 MiB of RAM.

`nix-daemon` runs as root with `sandbox = true` and `build-users-group = nixbld`, plus four build users. There are no substituters. The store is a tmpfs overlay over the read-only squashfs. The projected store paths are registered with hashes of their pruned contents, so `nix-store --verify --check-contents` holds. GC roots protect the running system and Nix.

`just check` boots the image twice. The first boot runs the base variant's probe. The second runs `check-nix.py`: the unprivileged `nobody` user builds a derivation through the daemon (`NIX_REMOTE=daemon`). That derivation fails unless it runs inside the sandbox. The probe then verifies store contents, collects garbage, verifies again and rebuilds.

## Files

| File | Role |
|---|---|
| `default.nix` | Builds store, initramfs, kernel and disk; `.check` boots it twice |
| `source/initramfs-init`, `source/console` | Stage 1 (tmpfs root, store overlay) and stage 2 (devpts, inittab) |
| `nix.nix` | Pinned Nix 2.34.9 (`nix-cli`): S3/AWS store disabled, Boost built without ICU |
| `source/project-nix.py` | Adds the Nix CLI, the sandbox shell, the libraries `ldd` resolves for them, and glibc nss_files/nss_dns |
| `source/register.py` | Writes the `--load-db` registration with NAR hashes of the projected (pruned) paths |
| `source/nix-setup` | Runs before the daemon: `nix.conf`, `nixbld1..4` build users, store permissions, `--load-db`, GC roots |
| `source/nix-probe`, `source/nix-demo.nix`, `check-nix.py` | Daemon test run in the guest |
| `kernel.nix`, `kernel.config`, `isolinux.cfg`, `pin.nix`, `check.py` | Same as busybox-initramfs (check expects a `/nix/store`) |
