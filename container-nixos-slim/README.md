# container-nixos-slim: a minimal NixOS userspace as an OCI/Docker image

A single-layer OCI image (also a `docker save` archive) holding a real, perlless NixOS 26.05
system closure: no kernel, kernel modules, initrd, bootloader, e2fsprogs, kmod, hwdb, Perl or
Python. NixOS's activation results and `/etc` come with the image. The entrypoint is a root login shell
(`bash --login`), not systemd. The image also has a registered Nix store and a system profile.

| Artifact (glibc) | Bytes | MiB |
|---|---:|---:|
| System closure (NAR, `nix path-info -S`, 222 paths) | 164,472,512 | 156.853 |
| Rootfs regular-file bytes in the layer | 161,857,522 | 154.36 |
| Uncompressed layer blob | 169,164,800 | 161.33 |
| `container-nixos-slim.tar` | 169,175,040 | 161.338 |
| `container-nixos-slim.tar.gz` (default, `gzip -9 -n`) | 58,213,539 | 55.517 |
| `container-nixos-slim.tar.xz` (`xz -9e`) | 31,929,356 | 30.450 |

`just size` prints these values from the build. The `.tar` is reproducible: `nix-build -A tar --check` passes.

`--arg musl true` builds the same system with musl as the target libc (`musl.nix` from
`../nixos-real`). See [musl](#musl).

## Comparison

- **nixos-real** (223,826,800 B / 213.5 MiB closure): this image's closure is **26.5 % smaller**
  (-59,354,288 B). Hypothesis H-c7a745c3 (≥ 15 %, ≤ 190,252,780 B, clean probe) **holds**.
  Roughly, the savings break down as follows. Kernel and initrd come to about 16.5 MiB. nixos-rebuild and its python3-minimal are 26.5 MiB.
  e2fsprogs is 6 MiB. kmod, kbd, switch-to-configuration and dhcpcd are smaller items. The two
  closure-size trims nixos-real already uses also apply here: the manager/generator PATH and no shutdown ramfs.
- **systemd-slim** (18.832 MiB compressed VM disk): that image is still 1.6× smaller than this
  `.tar.xz` and 2.9× smaller than the `.tar.gz`. The comparison is not like for like. systemd-slim prunes its store at
  file granularity and relinks systemd. This image ships whole, unmodified store paths with a valid Nix DB.
  You can verify it with `nix-store --verify --check-contents` inside the container.

The largest remaining paths are glibc (35.1 MB), systemd (22.8 MB), gcc-lib (10.3 MB), nix
(9.9 MB), util-linux (9.1 MB) and bash-interactive (7.4 MB).

## Run

```sh
just build          # nix-build -> ./result (.tar.gz)
just size           # exact byte counts
just check          # nix-build -E '(import ./. {}).check': format + rootfs probe in the sandbox
just podman-check   # podman load + podman run of source/probe
just run            # interactive NixOS login shell in podman
just musl=true check   # the same for the musl build
```

## How it is built

- `configuration.nix` sets `boot.isContainer` and uses the `perlless` and `minimal` profiles.
  It sets `system.switch.enable = false` and `services.userborn.static = true`, so passwd, group
  and shadow are generated at build time. There is no nixos-rebuild, DHCP, firewall, sudo,
  nano or nscd. `NIX_REMOTE` is forced to `local` because container-config.nix defaults it to the host's daemon.
- `overlay.nix` holds nixos-real's package overrides, copied verbatim so their derivations stay
  cached. There is one change: systemd is built with `withKmod = false` and `withVConsole = false`. `systemdMinimal` is pinned back to `withKmod = true`
  so that util-linux, PAM and libcap are not rebuilt.
- `source/mkrootfs` copies the closure and registers it with the image's Nix. It sets the
  registration time to 1 for reproducibility. It creates `/nix/var/nix/profiles/system`
  and then performs what `$toplevel/activate` does on boot: `/bin/sh`, `/usr/bin/env`,
  `/run/current-system`, and `/etc` via `source/setup-etc.py`. The `specialfs` mounts are
  left to the runtime. If NixOS ever adds an activation snippet beyond `binsh etc specialfs usrbinenv`, the build fails.
- `/etc` uses the layout of NixOS's etc overlay: store symlinks, plus regular files for the entries
  that have a mode. That overlay can't be mounted in an unprivileged container (it needs erofs).
  `hosts` and `hostname` are shipped as regular files (`mode = "0644"`). Container runtimes
  bind-mount over them, and through a store symlink that mount landed on the store path. In the
  first podman run, `nix-store --verify` then reported `…-hosts` and `…-etc-hostname` as modified.
  `check-oci.py` now asserts that these files are not symlinks.
- `source/oci.py` is the deterministic single-layer writer from `../container-nix-tiny`; only its
  in-memory bound changed, to 512 MiB. It runs under `unshare -Ur` so that it can read the mode-000 `/etc/shadow`.
  `check-oci.py` keeps container-nix-tiny's format checks. It also asserts the following: the store equals
  the closure, none of the excluded packages are present (kernel, initrd, grub, syslinux, e2fsprogs, kmod, perl, hwdb,
  python), the activation symlinks, the file modes, and that PATH and Cmd resolve inside the layer.

## Nix check output (glibc)

```
OCI_FORMAT_OK layer=169164800 entries=10108 hardlinks=515 store_paths=222 config=sha256:5930d082ec694b5ecb38087fae4cd27a8155d4d915021f327957c96fc2940c22 layer_digest=sha256:b0d642a7f3b99b0cc226297c93cba788483729c4f7f0756bd8c4437995357e7f
OS_RELEASE_OK NixOS 26.05 (Yarara)
NIXOS_VERSION_OK 26.05.15577.02c2b5b48355 (Yarara)
ETC_OK 106 entries
ENVIRONMENT_OK SHELL=/run/current-system/sw/bin/bash 5.3.9(1)-release
systemd 260 (260.5)
UTILITIES_OK libc=glibc
nix (Nix) 2.34.9+1
STORE_OK 222 paths
CONTAINER_OK
```

The probe runs as root in a user+mount+pid namespace, entered with `pivot_root` and `env -i`.
In this single-id namespace it sets `NIX_CONFIG=build-users-group =`, because Nix would chown the store to
the unmapped nixbld gid. Rootless podman maps that gid, so `podman-check` doesn't set this.

## Podman smoke test (podman 5.8.7, rootless, host)

```
$ just podman-check
Loaded image: localhost/container-nixos-slim:latest
podman run --rm -i localhost/container-nixos-slim:latest /run/current-system/sw/bin/bash --login -s <source/probe
OS_RELEASE_OK NixOS 26.05 (Yarara)
NIXOS_VERSION_OK 26.05.15577.02c2b5b48355 (Yarara)
ETC_OK 107 entries
ENVIRONMENT_OK SHELL=/run/current-system/sw/bin/bash 5.3.9(1)-release
systemd 260 (260.5)
UTILITIES_OK libc=unchecked
nix (Nix) 2.34.9+1
reading the Nix store...
checking path existence...
checking link hashes...
checking store hashes...
STORE_OK 222 paths
CONTAINER_OK

$ printf '...' | podman run --rm -i localhost/container-nixos-slim:latest   # default Cmd
PRETTY_NAME="NixOS 26.05 (Yarara)"
uid=0(root) gid=0(root) groups=0(root)
PATH=/run/wrappers/bin:/root/.nix-profile/bin:/nix/profile/bin:/root/.local/state/nix/profile/bin:/etc/profiles/per-user/root/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin
/nix/store/rhzmhqfpw5rl3jlj8rym82f2ipz20ana-nixos-system-nixos-26.05.15577.02c2b5b48355
-rw-r--r-- 1 root root  13 /etc/hostname
-rw-r--r-- 1 root root 152 /etc/hosts
-rw-r--r-- 1 root root 250 /etc/resolv.conf
```

There is one extra `/etc` entry under podman: the runtime's `resolv.conf`.

## Limitations

- systemd is in the closure because NixOS requires it, but it is not the entrypoint. Booting `/init` under
  `podman --systemd` is not tested. If it were, the etc activation would try an erofs overlay mount.
- `/run/wrappers` (setuid wrappers) is not populated. It is a systemd service under perlless, and
  root needs no wrappers. Runtimes that mount a tmpfs on `/run` (podman does not by default)
  would hide `/run/current-system`, which PATH and Cmd use.
- The image is immutable. A configuration change means a new image; there is no `nixos-rebuild switch` inside it.
- The NixOS `EDITOR=nano` default remains in the environment, although nano is disabled.

## musl

`just musl=true size` / `nix-build --arg musl true` produce the same system, cross-built with
`x86_64-unknown-linux-musl` as the target. It reuses nixos-real's musl overlay, which also drops grep -P and bash loadable builtins.
Only systemd, dbus, dbus-broker and shadow had to be built locally.

| Artifact | glibc bytes | musl bytes | musl vs glibc |
|---|---:|---:|---:|
| System closure (NAR) | 164,472,512 | 108,699,496 (103.664 MiB, 219 paths) | -33.9 % |
| Uncompressed layer blob | 169,164,800 | 118,517,760 | -29.9 % |
| `.tar` | 169,175,040 | 118,528,000 | -29.9 % |
| `.tar.gz` | 58,213,539 | 39,794,055 (37.951 MiB) | -31.6 % |
| `.tar.xz` | 31,929,356 | 20,894,312 (19.926 MiB) | -34.6 % |

The musl closure is 51.4 % smaller than nixos-real's glibc closure. It is 34.9 % smaller than
nixos-real's own musl candidate (166,925,312 B). The musl `.tar.xz` is 1.06× systemd-slim's 18.832 MiB VM disk.
Both the nix check and podman-check pass with `UTILITIES_OK libc=musl`: the probe
asserts that `bash` uses the `ld-musl-x86_64` loader. `nix-build -A tar --arg musl true --check` is also reproducible.
Glibc stays the default, as in nixos-real: the musl build needs local cross-compilation that no binary cache carries.
