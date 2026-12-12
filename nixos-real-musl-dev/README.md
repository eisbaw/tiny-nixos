# Native-musl NixOS development VM

A real, persistent NixOS VM whose **default development packages and build tools use musl**, not just its initial operating system. It retains ordinary `nix-shell -p`, sandboxed multi-user Nix, HTTPS, declarative rebuilds and boot-menu generations.

**Experimental: the native SDK feasibility gate passes; the new VM's build and boot gates are still being validated. No release disk size is claimed yet.** The existing [nixos-real](../nixos-real/) remains unchanged. Its 353 MiB musl candidate cross-compiles from GNU and later downloads a GNU SDK; this variant instead uses musl as both build and host platform.

## Build and test

From this folder, inside the repository's `nix develop` shell on x86-64 Linux:

```sh
just build                  # immutable image -> ./result
just size
just check                  # offline three-boot shell/build/generation test
just check online=true      # six boots, cold HTTPS provisioning and local rebuild/rollback
just run                    # persistent ./disk.img; Ctrl-A X quits
```

Or from the repository root:

```sh
nix build .#nixos-real-musl-dev
nix build .#checks.x86_64-linux.nixos-real-musl-dev
```

The root filesystem is **uncompressed writable ext4**. The initrd is xz-compressed and the kernel uses ordinary self-compressed `bzImage`. The serial console grants passwordless root access; this is an experimental development VM, not a hardened production configuration. There is no SSH server.

## Development in the guest

Source trees and compiler tools require additional disk space. With QEMU stopped, grow the writable copy, **not** the immutable release image:

```sh
truncate -s +8G disk.img
```

After booting:

```sh
echo ',+' | sfdisk --no-reread --no-tell-kernel -N 1 /dev/vda
partx -u /dev/vda
resize2fs /dev/vda1
nix-channel --update
nix-shell -p hello --run hello
nix-shell -p hello --pure --run 'printf "int main(void) { return 0; }\n" | "$CC" -x c - -o /tmp/example && /tmp/example'
# Edit /etc/nixos/base-configuration.nix, then:
nixos-rebuild switch
nixos-rebuild list-generations
nixos-rebuild switch --rollback
```

The tests use 2 GiB RAM online and a disposable extra 8 GiB disk allowance (`NIXOS_MUSL_DEV_EXTRA_GIB` changes the online allowance). These are validation resources, not release-size savings. Final disk, NAR, download and scratch measurements will be recorded after the VM gates pass.

## Package-set boundary

`musl.nix` sets both build and host to `x86_64-unknown-linux-musl`. The pinned nixpkgs uses its standard **minimal-bootstrap** source chain on x86-64; no custom bootstrap archive, relabeled cross-compiler or libc ABI substitution is used.

`native.nix` is the common native-musl constructor for guest imports and host build tools, with portability fixes in `package-overlays.nix`. `/etc/nixpkgs-musl` is a managed import wrapper around the pinned root channel. Its `default.nix` uses that constructor; its `nixos`, `lib` and `pkgs` entries forward to the channel so NixOS module/source lookup still works. The wrapper precedes user channels after login initialization and is also in the client `nix.conf` fallback for callers without `NIX_PATH`. Updating the channel must not replace the wrapper or silently select GNU tools.

The guarantee is for documented **default-import workflows**, including their guest-executed build tools. It is not a claim that every nixpkgs package supports musl. Explicit GNU imports, flakes selecting other package sets, and raw `nix-env` channel attributes are outside the guarantee. Unsupported musl packages must fail rather than fall back to glibc. The security wrappers still read glibc's `unsecvars.h` as non-ELF source data; no GNU libc runtime is needed for that header.

## Validation and measurements

The parent/model-panel review corrected an initial bootstrap assumption: the ARM-only prebuilt-bootstrap table is not used on x86-64. A native SDK containing stdenv, GCC, `bashInteractive`, `hello` and a freshly compiled C probe has been realized and executed. Its 62-path closure measures **361,814,736 NAR bytes**, and the audit finds no glibc ELF requirements in 221 ELF objects. This is a feasibility/SDK measurement, **not the new image's size**. The minimal-bootstrap test result is available from the upstream cache; it was not rebuilt from scratch.

`audit.py` checks the initial closure/initrd and **all valid guest store paths** after development and rebuild operations, rather than only the current system profile. `audit-check.nix` requires GNU dynamic ELF, static ELF and interpreter-script controls to fail. Static-ELF runtime signatures are supplemented by host package/compiler provenance checks.

The offline fixture is an explicit disposable source/SDK binary-cache disk, not a production sidecar. Online tests leave the SDK cold during the first three boots, then provision it through the ordinary HTTPS/default package workflow. Both ordinary and pure shells are checked as root and an unprivileged user, including a competing user channel and an environment-less import. A source derivation absent from the fixture must compile in the guest. Positive/negative password tests, non-root sandboxed builds and store verification remain. Online tests rebuild edited configuration, boot it, roll back and boot the original generation again.

Plans, panel reports, failures and results are tracked in the repository's [`hyp`](../hyp/) and Backlog records. No tests are disabled to bypass native-musl failures, and registered store paths are not edited. The static Nix recipe inherits nix-tiny's existing serverless mbedTLS feature diet, whose server-dependent upstream suite is disabled; the VM's HTTPS gate remains required.

## Files

- `default.nix`: native system generations, raw image, validation fixture and checks.
- `configuration.nix`, `musl.nix`, `development.nix`, `package-set.nix`, `native.nix`, `package-overlays.nix`: operating system and shared, protected native-musl package defaults.
- `static-linker.nix`: absolute static-target compiler selection and raw linker search path, without replacing the compiler.
- `kernel.nix`, `kernel.config`: built-in-driver kernel.
- `nix-static.nix`, `nix-tiny-nix.nix`, `source/`: self-contained static Nix and source probes.
- `check.py`, `check-online.sh`, `audit.py`, `audit-check.nix`: boot and libc gates.
- `pin.nix`, `justfile`: pinned nixpkgs and common commands.

[MIT license](../LICENSE).
