# container-nix-tiny: nix-tiny as an OCI/Docker container image

[nix-tiny](../nix-tiny/)'s userspace without the boot stack: its static GCC-LTO musl Nix 2.34.9, a static BusyBox, the CA bundle, `/etc/{passwd,group,nix/nix.conf,ssl/certs}` and a registered `/nix/var/nix/db`. No kernel, initrd or bootloader. The image is **4,777,580 B as `.tar.gz`** (the `podman load` / `docker load` format, `nix-build`'s output) and **3,829,696 B as `.tar.xz`**. Every output is bit-reproducible (`nix-build --check` passes for `.tar`, `.tar.gz` and `.tar.xz`).

## Sizes

`just size` (`nix-build -A sizes`) prints all of these:

| Archive | Bytes | MiB |
|---|---:|---:|
| `.tar` (uncompressed; also what podman stores) | 10,915,840 | 10.410 |
| **`.tar.gz`** (`gzip -9 -n`) | **4,777,580** | **4.556** |
| `.tar.xz` (`xz -9e`) | 3,829,696 | 3.652 |

| Content | Bytes |
|---|---:|
| `nix` (static, stripped, LTO; every `nix-*` name is a symlink to it) | 9,896,424 |
| `busybox` (57 applets, all hard links to one file) | 429,800 |
| `ca-bundle.crt` | 465,576 |
| `db.sqlite`, `/etc`, tar headers | ≈124,000 |

BusyBox is nix-tiny's allnoconfig build minus the applets only a VM needs (init, halt/poweroff/reboot, mount/umount, switch_root/pivot_root/chroot, mknod, dmesg, udhcpc/ifconfig/route, ping): 474,336 → 429,800 B. The container runtime provides `/dev`, `/proc`, mounts and networking.

### Pricing the kernel and boot stack

| | Bytes |
|---|---:|
| nix-tiny VM disk image (MBR loader, bzImage, initrd.xz, squashfs store) | 5,220,352 |
| container-nix-tiny `.tar.xz` | 3,829,696 |
| difference | 1,390,656 (26.6% of the VM) |
| container-nix-tiny `.tar.gz` | 4,777,580 (442,772 below the VM) |

The 1.39 MB difference is not all boot stack. nix-tiny's kernel is 1,573,888 B and its MBR is 512 B, and both are gone here. The initrd's BusyBox and scripts (≈225 KB) are replaced by the container's own copy. The rest is compression format. The container compresses the whole archive in one xz stream, while nix-tiny keeps the store in 1 MiB squashfs blocks that it can run from directly without unpacking (≈190 KB per nix-tiny's README). Formats aren't interchangeable: a container runtime unpacks the image to 10.9 MB on disk, and the VM never unpacks its store.

### Single layer vs `dockerTools.buildLayeredImage`

`passthru.layered` builds the same rootfs (same `source/mkrootfs`, same image config) with `pkgs.dockerTools.buildLayeredImage`. It puts each store path in its own layer (3 layers: ca-bundle, nix, customisation) and tars the customisation layer with `--hard-dereference`. Both images pass the same podman probe.

| Archive | Single layer | buildLayeredImage | Single vs layered |
|---|---:|---:|---:|
| `.tar` | 10,915,840 | 35,440,640 | −69.2% |
| whole archive `gzip -9 -n` | 4,777,580 | 17,712,972 | −73.0% |
| stock buildLayeredImage (`pigz -6`) | | 18,065,373 | −73.6% |
| whole archive `xz -9e` | 3,829,696 | 3,828,148 | **+0.04%** |
| sum of layers, each `gzip -9` (registry push) | 4,773,570 | 17,757,127 | −73.1% |
| sum of layers, each `xz -9e` | 3,828,248 | 3,891,084 | −1.6% |

Attribution (an ad-hoc measurement, not in `sizes`): rewriting the single layer with the hard links dereferenced gives 35,420,160 B tar, 17,756,653 B gzip and 3,830,348 B xz. That's within 474 B of the layered per-layer gzip sum. **The whole gzip gap comes from the 57 dereferenced BusyBox copies (≈24.5 MB), none of it from layering.** gzip's 32 KiB window can't see the duplicates. xz's 64 MiB dictionary removes them, so under xz single vs multi layer is a wash (−1.6% per layer, +0.04% whole archive).

## Hypotheses

- **Size** (OCI `.tar.xz` < 4.0 MiB and `.tar.gz` < 5.5 MiB, with evaluation and a trivial build working inside): **holds**. 3.652 MiB and 4.556 MiB. The probe passes in the build sandbox and in rootless podman.
- **Single vs multi layer** (single-layer deterministic tarball with hard-linked aliases ≥ 5% smaller than buildLayeredImage): **holds for gzip** (−73.0% archive, −73.1% registry), **falsified for xz** (+0.04% archive, −1.6% per layer). The mechanism is the hard links, not the layer count. A layered image that kept the hard links would be about as small.

## What works

- `nix --version`, `nix-instantiate --eval`, `nix-store --verify --check-contents`, builds, `nix-collect-garbage`. The shipped closure is kept alive by `nix/var/nix/gcroots`.
- Single-user Nix as the container's root: `build-users-group =` (no build users), `sandbox = false` by default, `sandbox-fallback = false`. A requested sandbox that can't be set up is an error, never a silent unsandboxed build.
- The Nix sandbox works where the runtime allows nested namespaces and a fresh `/proc`. That covers `podman run --security-opt 'unmask=/proc/*' --security-opt seccomp=unconfined`, `--privileged`, and the Nix build sandbox (see `check`). Rootless podman's defaults don't. With no options, Nix reports "this system does not support the kernel namespaces that are required for sandboxing". With only `unmask=ALL`, podman's seccomp profile blocks `sethostname` ("cannot set host name"). With only `seccomp=unconfined` or `--cap-add SYS_ADMIN`, the masked `/proc` can't be remounted.
- HTTPS substitution from cache.nixos.org with signature checking (`NIX_SSL_CERT_FILE` in the image config). Checked manually: `nix store info --store https://cache.nixos.org` and `nix-store -r /nix/store/vmg6…-hello-2.12.3` in rootless podman printed `Hello, world!`. That test is not in `check`, which is offline.

## Image format

One archive that is both an OCI image layout (`oci-layout`, `index.json`, `blobs/sha256/…`) and a `docker save` archive (`manifest.json` naming the same blobs), the layout Docker ≥ 25 writes. It holds one uncompressed layer (`application/vnd.oci.image.layer.v1.tar`) in PAX format, sorted, with mtime 0, uid/gid 0 and empty user/group names. BusyBox applets are hard links: the first name in sort order, `bin/[`, carries the data. JSON is canonical (sorted keys, no whitespace). The tag is `localhost/container-nix-tiny:latest`. The store database's `registrationTime` is pinned to 1, because `--load-db` stamps the wall clock. Nix's 8 MiB `gc-reserved-space` ballast and the empty `nix/store/.links` aren't shipped, since Nix recreates both.

## Checks

`just check` (`nix-build -E '(import ./. {}).check'`) runs in the Nix build sandbox:

1. `check-oci.py` validates the `.tar.gz` and `.tar.xz` independently of the writer. It checks that the OCI index, manifest and docker `manifest.json` agree, every blob's sha256 and size, `diff_ids` against the layer, and that there are no unreferenced files. On the layer it checks root ownership, mtime 0, normalized relative names, sort order, that parents exist, that hard links point to earlier entries, the single `bin/` hard-link group, the required files, the exact store contents, and that every `PATH` entry exists.
2. It extracts the layer and enters it the way runc does: `unshare -Urmpf`, bind-mount the root, mount `/proc`, rbind `/dev`, `pivot_root`, then the image's `Env`. Then it runs `source/probe` with `PROBE_REQUIRE_SANDBOX=1`, so the sandboxed build must succeed. The one concession is `require-drop-supplementary-groups = false`: an unprivileged `unshare -Ur` has to deny `setgroups(2)`. Rootless podman maps ids through `newgidmap` and doesn't need it.

`source/probe` evaluates `1 + 1` and runs `nix-store --verify --check-contents`. It builds a derivation unsandboxed and then sandboxed. Each builder checks whether it can see `/etc/nix/nix.conf`, so the build fails unless the mode is real, and the two derivations differ so neither can stand in for the other. Finally it garbage-collects, then checks that Nix and the CA bundle are still valid and re-verifies.

Last `check` output (abridged):

```
OCI_FORMAT_OK layer=10905600 entries=103 hardlinks=57 config=sha256:4ce86e7ad7bc… layer_digest=sha256:8dc4c9fdcb2f…
OCI_FORMAT_OK layer=10905600 entries=103 hardlinks=57 config=sha256:4ce86e7ad7bc… layer_digest=sha256:8dc4c9fdcb2f…
nix (Nix) 2.34.9+1
BUILD_UNSANDBOXED_OK /nix/store/2g6lhvlhcnn8ylana75wl9y4zanj3d7l-container-probe-unsandboxed
BUILD_SANDBOXED_OK /nix/store/47s043k4a2q880qxs4np0i4g8vpckjd2-container-probe-sandboxed
deleting '/nix/store/2g6lhvlhcnn8ylana75wl9y4zanj3d7l-container-probe-unsandboxed'
deleting '/nix/store/47s043k4a2q880qxs4np0i4g8vpckjd2-container-probe-sandboxed'
CONTAINER_OK
```

`just podman-check` loads the image into the host's podman and runs the probe twice, with default rootless options and with the sandbox options. podman 5.8.7, rootless, x86-64 NixOS host (abridged):

```
Copying blob sha256:8dc4c9fdcb2f874f019907713f69c2558edccb70378ab54b8dabc738b1e28fbb
Copying config sha256:4ce86e7ad7bcc218f20b20bf6384095968f3a1c4afbb2ef891128f86fb4e495a
Loaded image: localhost/container-nix-tiny:latest
podman run --rm -i localhost/container-nix-tiny:latest sh -s <source/probe
nix (Nix) 2.34.9+1
BUILD_UNSANDBOXED_OK /nix/store/2g6lhvlhcnn8ylana75wl9y4zanj3d7l-container-probe-unsandboxed
error: this system does not support the kernel namespaces that are required for sandboxing; use '--no-sandbox' to disable sandboxing
BUILD_SANDBOXED_UNAVAILABLE
CONTAINER_OK
podman run --rm -i -e PROBE_REQUIRE_SANDBOX=1 --security-opt 'unmask=/proc/*' --security-opt seccomp=unconfined localhost/container-nix-tiny:latest sh -s <source/probe
nix (Nix) 2.34.9+1
BUILD_UNSANDBOXED_OK /nix/store/2g6lhvlhcnn8ylana75wl9y4zanj3d7l-container-probe-unsandboxed
BUILD_SANDBOXED_OK /nix/store/47s043k4a2q880qxs4np0i4g8vpckjd2-container-probe-sandboxed
CONTAINER_OK
```

`podman load` also accepts the `.tar.xz` and the stock buildLayeredImage `.tar.gz`, and the layered image passes the same probe. `podman images` reports 10.9 MB for the single-layer image and 35.4 MB for the layered one. Docker itself wasn't tested, because `docker` on the test host is podman.

## Build and run

```sh
just build         # nix-build -> ./result (.tar.gz)
just size          # exact sizes, incl. buildLayeredImage comparison
just check         # format validation + probe in the build sandbox
just podman-check  # podman load + probe, without and with the Nix sandbox
just run           # podman load + interactive shell
```

## Files

| File | Role |
|---|---|
| `default.nix` | Image (`.tar.gz`); passthru `tar`, `imageXz`, `layered.{tar,gz,xz,stock}`, `sizes`, `check` |
| `source/mkrootfs` | Root filesystem: BusyBox hard links, `/etc`, store copy, `--load-db`, GC roots. Shared with the layered build |
| `source/oci.py` | Deterministic single-layer OCI-layout + docker-archive writer |
| `check-oci.py` | Independent archive and layer validator |
| `source/probe` | In-container probe (stdin to `sh -s`) |
| `source/nix.conf` | Single-user Nix configuration |
| `source/layer-sizes.py` | Per-layer compressed sizes (registry view) |
| `busybox.nix` | BusyBox applet list (nix-tiny's minus VM-only applets) |
| `nix.nix`, `source/nix-no-brotli.patch`, `pin.nix` | Copied from nix-tiny (each variant folder is self-contained) |
