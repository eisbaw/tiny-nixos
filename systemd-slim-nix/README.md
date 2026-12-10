# NixOS systemd-slim with nix-daemon

This is [systemd-slim](../systemd-slim/) with a projected Nix store and `nix-daemon` as a systemd service. The NixOS toplevel is unchanged, because the store manifest and init scripts depend on it. Instead, `early-init` mounts a tmpfs overlay over the squashfs store and writes `nix-daemon.service` into `/run/systemd/system`. The service's `ExecStartPre` adds the build users. To do so it briefly lifts userborn's read-only bind mounts of `/etc/passwd` and `/etc/group`. The disk is 30,711,808 bytes (29.289 MiB).

The image needs **256 MiB of RAM**. At 160 MiB, code pages from the xz squashfs are evicted and decompressed again until the daemon probe takes almost two minutes. At 192 MiB it takes 35 s, and at 256 MiB 8 s (measured under KVM).

`nix-daemon` runs as root with `sandbox = true` and `build-users-group = nixbld`, plus four build users. There are no substituters. The store is a tmpfs overlay over the read-only squashfs. The projected store paths are registered with hashes of their pruned contents, so `nix-store --verify --check-contents` holds. GC roots protect the running system and Nix.

`just check` boots the image twice. The first boot runs the base variant's probe. The second runs `check-nix.py`: the unprivileged `nobody` user builds a derivation through the daemon (`NIX_REMOTE=daemon`). That derivation fails unless it runs inside the sandbox. The probe then verifies store contents, collects garbage, verifies again and rebuilds.

## Files

| File | Role |
|---|---|
| `default.nix` | Restores the systemd-slim store, adds Nix, builds initramfs, kernel and disk; `.check` boots it twice |
| `early-init` | Stage 1 with the store overlay and the runtime `nix-daemon.service` |
| `nix.nix` | Pinned Nix 2.34.9 (`nix-cli`): S3/AWS store disabled, Boost built without ICU |
| `source/project-nix.py` | Adds the Nix CLI, the sandbox shell, the libraries `ldd` resolves for them, and glibc nss_files/nss_dns |
| `source/register.py` | Writes the `--load-db` registration with NAR hashes of the projected (pruned) paths |
| `source/nix-setup` | Runs before the daemon: `nix.conf`, `nixbld1..4` build users, store permissions, `--load-db`, GC roots |
| `source/nix-probe`, `source/nix-demo.nix`, `check-nix.py` | Daemon test run in the guest |
| `plugins.nix`, `optimize.py`, `install-plugins.py`, `applets.py` | systemd-slim size reductions |
| `experiment.nix`, `toplevel.txt`, `store-manifest.json.gz`, `restore.py`, `vm-hwdb.bin`, `kernel.nix`, `kernel.config`, `isolinux.cfg`, `pin.nix`, `check.py` | Same as systemd-slim |
