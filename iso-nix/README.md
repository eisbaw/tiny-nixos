# iso-nix: iso-slim with a static, sandboxed nix-daemon

This is [iso-slim](../iso-slim/) (systemd-slim's pruned NixOS 26.05 store, NixOS activation, systemd 260.5 as PID 1, hybrid ISO that boots from QEMU `-cdrom -boot d`) plus [nix-tiny](../nix-tiny/)'s static LTO musl Nix 2.34.9 as a multi-user, sandboxed `nix-daemon`. The store is a tmpfs overlay over the read-only squashfs on the CD, as in [systemd-slim-nix](../systemd-slim-nix/).

The ISO is **22,810,624 bytes (21.754 MiB)**:

| Image | Bytes | MiB | Nix delta over its base |
|---|---:|---:|---:|
| `iso-slim` (base: no Nix) | 19,513,344 | 18.609 | |
| **`iso-nix`** (static LTO musl Nix) | **22,810,624** | **21.754** | **+3,297,280 (+3.145 MiB)** over iso-slim |
| `systemd-slim-nix` (dynamic glibc Nix, raw disk, virtio) | 30,711,808 | 29.289 | +10,964,992 (+10.457 MiB) over systemd-slim |

iso-nix is 7,901,184 B (7.535 MiB) smaller than systemd-slim-nix. Nix costs 3.145 MiB here against 10.457 MiB there, 3.3x less. Most of the gap is the dynamic Nix's projected libraries (Boost, libstdc++, curl, OpenSSL, sqlite, libgit2 and more). The static binary replaces all of them.

Where the +3,297,280 B goes:

- **Squashfs partition:** 15,552,512 → 18,821,120 B (+3,268,608). This is the stripped static `nix` binary (9,896,424 B uncompressed, the only file of `nix-tiny-2.34.9+1`; `nix-daemon`, `nix-store`, … are symlinks to it), xz-compressed with 1 MiB blocks and BCJ x86.
- **ISO9660 session:** 3,960,832 → 3,989,504 B (+28,672). `initrd.xz` grew by the `--load-db` registration (351 paths with NAR hashes) plus `nix-setup`, `nix-probe` and `nix-demo.nix`. The bzImage is iso-slim's, byte for byte: systemd-slim's config already has overlayfs and the namespaces the sandbox needs.

## Run

```sh
just build     # or: nix-build          -> ./result is the .iso file
just size
just check     # or: nix-build -E '(import ./. {}).check'   (two -cdrom -boot d boots, TCG, 256 MiB)
just run       # interactive serial console (Ctrl-A X quits); `sh /run/nix-probe` runs the daemon probe
just clean
```

## Deltas vs iso-slim

1. **Only iso-slim's default layout.** The squashfs is an appended MBR partition 2, with no xorriso pad and no cylinder alignment. iso-slim measures `layout = "embedded"` and `pad = true`, and Nix does not interact with either, so they are not knobs here. The build still fails if libisofs logs cylinder alignment.
2. **`nix.nix` and `source/nix-no-brotli.patch`** are nix-tiny's, byte for byte (GCC, LTO, `-Os`, gc-sections, mbedTLS curl, no S3/brotli/cpuid, stripped and `nuke-refs`'d). The closure of `nix.cli` is itself. `cp -a` adds it to the projected store, with no `ldd` projection (systemd-slim-nix needs `project-nix.py` for that).
3. **Sandbox shell:** nix-tiny's Nix embeds none. `nix.conf` sets `sandbox-paths = /bin/sh=/bin/busybox`, the static BusyBox that `early-init` copies to the tmpfs root anyway.
4. **`early-init`** mounts the squashfs (loop over `/dev/sr0` at partition 2's MBR offset, as iso-slim) on `/nix/.ro-store`, a tmpfs at `/nix/.rw-store`, and the overlay on `/nix/store`. It writes `nix-daemon.service` to `/run/systemd/system`, since the NixOS config (`image-based-appliance`, `nix.enable = false`) is iso-slim's unchanged. The toplevel, `toplevel.txt` and `store-manifest.json.gz` are iso-slim's too. The unit sets `TimeoutStartSec=300`, because under TCG from the CD `nix-setup` takes about 45 s. That is close to systemd's default start timeout, and one early check run (before the probes printed diagnostics) failed to start the daemon for an unlogged reason. That cause is suspected, not proven.
5. **`source/nix-setup`** (from systemd-slim-nix) writes `nix.conf`, adds `nixbld1..4` (briefly lifting userborn's read-only bind mounts), `--load-db`s the registration, and **roots every path in `/nix/.ro-store`**. Without that, `nix-collect-garbage` deleted shipped, boot-traced paths such as `lvm2-2.03.39-scripts`, `libxmu` and `xauth`. `register.py` keeps only references between shipped paths, so a path whose referrer was pruned is unreachable from the system closure. Deleting a lower-layer path frees no RAM (it only adds a whiteout) and breaks whatever the boot trace saw use it. **systemd-slim-nix has the same defect** (same `register.py` and roots): its probe only re-verifies the remaining store, which passes.

## Validation

`nix-build -E '(import ./. {}).check'` boots the ISO twice, from `-cdrom <iso> -boot d` as the only drive, under TCG with 256 MiB and `-smp 2`:

- **`check.py`** is iso-slim's probe. It checks autologin as root, systemd as PID 1, NixOS 26.05, kernel 6.18.66, `is-system-running --wait` = `running` (so `nix-daemon.service` must not have failed), PAM session, NSS, `/dev/sr0` present and `/dev/vda` absent, `loop0` backed by `/dev/sr0` mounted on `/nix/.ro-store`, overlay on `/nix/store`, and no failed units. On failure it prints the failed units and journal warnings and stops, instead of waiting out the timeout.
- **`check-nix.py`** runs `source/nix-probe`. It checks that the store is the overlay and that the running `nix-daemon` is nix-tiny's binary, with `sandbox = true` and `build-users-group = nixbld`. User `nobody` then builds `nix-demo.nix` through the daemon (`NIX_REMOTE=daemon`). The builder exits 1 if `/root` or `/run/nix-demo.nix` is visible, so an unsandboxed build (for example a silent `sandbox-fallback`) fails. After that come `nix-store --verify --check-contents`, `nix-collect-garbage`, an assertion that every `/nix/.ro-store` path still exists in `/nix/store`, `--verify --check-contents` again, and the rebuild. On failure it prints the `nix-daemon` journal.

Passing run (TCG, inside the Nix build sandbox):

```
store: /dev/sr0 offset 3989504
VERIFIED_63072
=== iso-nix base probe: OK (95 s)
nix (Nix) 2.34.9+1
building '/nix/store/r2xifh282v0q8za079m7m4d62frzfc5a-daemon-sandbox-probe.drv'...
deleting '/nix/store/c4sz8ywrskx32bva4wlv7dp6qq3a16yz-daemon-sandbox-probe'
deleting '/nix/store/r2xifh282v0q8za079m7m4d62frzfc5a-daemon-sandbox-probe.drv'
building '/nix/store/r2xifh282v0q8za079m7m4d62frzfc5a-daemon-sandbox-probe.drv'...
DAEMON_OK_42
=== iso-nix nix-daemon probe: OK (152 s)
```

GC deletes only the probe's own unrooted output and `.drv`.

## Hypothesis

- **H-687efcc0** (static LTO musl Nix with pruned-NAR registration costs at most 4.5 MiB over iso-slim, ≤ 24,231,936 B, with the multi-user sandboxed daemon probe passing from `-cdrom`): **supported.** The ISO is 22,810,624 B, +3,297,280 B (+3.145 MiB) over iso-slim and 1,421,312 B (1.355 MiB) under the threshold. Both probes pass from `-cdrom -boot d` under TCG at 256 MiB.

## Not done

- The minimum guest RAM was not searched; 256 MiB is iso-slim's figure.
- `nix-setup`'s 45 s under TCG was not profiled (candidates: first page-in of the 10 MB binary from xz squashfs over emulated ATAPI, `--load-db`).
- Network and substituters: the ISO has no CA bundle and `substituters =` is empty. Adding nix-tiny's CA bundle would cost about 148 KB xz.
- The GC-root defect was fixed here only, not in systemd-slim-nix.
