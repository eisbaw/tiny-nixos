# Minimal, rebuildable NixOS VM — initrd-less

A **362,807,296-byte (346 MiB) raw BIOS VM disk**, with a **206,232,688-byte uncompressed system closure** (289 paths) at the current tested checkpoint. This is a real NixOS installation on writable ext4, not an ISO or a pruned store projection. It has NixOS activation, a system profile, a boot menu with generations, `nix-shell`, sandboxed builds, switching and rollback.

The root filesystem and disk are **not compressed**. There is **no initrd**: the kernel mounts the ext4 root itself (see [Boot path](#boot-path-no-initrd)); the kernel uses the conventional self-compressed `bzImage` boot format. Free space and ext4 overhead are included in the raw disk size; source downloads and compiler toolchains are separate costs. These figures are not comparable to the other variants' compressed squashfs sizes.

## Build and use

From this folder, inside the repository's `nix develop` shell:

```sh
just build                  # ./result is the immutable build output
just size
just run                    # creates and retains writable ./disk.img; Ctrl-A X quits
just check                  # offline three-boot regression test
just check online=true      # networked test, disposable disk, 2 GiB RAM
```

`just run` uses virtio networking with QEMU user-mode NAT and 1 GiB RAM. The serial console logs in as root without a password: this is an experimental VM, not a hardened production configuration. There is no SSH client or server.

The editable configuration is installed in `/etc/nixos`. For a local rebuild, first make room for nixpkgs and build tools. The base image has enough free space for the small generation used by the offline test, **not** a complete development toolchain. On the host, with QEMU stopped:

```sh
truncate -s +4G disk.img
```

Then in the guest:

```sh
echo ',+' | sfdisk --no-reread --no-tell-kernel -N 1 /dev/vda
partx -u /dev/vda
resize2fs /dev/vda1
nix-channel --add https://releases.nixos.org/nixos/26.05/nixos-26.05.15577.02c2b5b48355 nixos
nix-channel --update
nix-shell -p hello --run hello
# Edit /etc/nixos/configuration.nix, then:
nixos-rebuild switch
nixos-rebuild list-generations
nixos-rebuild switch --rollback
```

Alternatively, build a system on the host and deliver its closure through a binary cache; the guest can install it with `nixos-rebuild switch --no-reexec --store-path /nix/store/…-nixos-system-…`. `--no-reexec` is necessary without a channel because the pinned rebuild tool otherwise tries to rebuild itself from `<nixpkgs/nixos>`, even with `--store-path` or `--rollback`.

The complete five-boot networked test passes on the **365 MiB initrd-less checkpoint**: the pinned channel installs, `nix-shell -p hello --run hello` works, a C program compiles and runs inside that shell, `nixos-rebuild switch` builds and activates edited configuration, and the VM reboots into that locally built generation. The online stage also asserts a clean ext4 journal (no recovery or orphan messages) after every reboot, since the shutdown ramfs pivot is disabled for this plain virtio root. The earlier 389 MiB initrd-less checkpoint and the 400 MiB, 431 MiB, 467 MiB, 479 MiB and 497 MiB checkpoints (all with an initrd) also passed the online tests.

On the 497 MiB checkpoint, the small test generation added `hello` in **11 new store paths totaling 1,004,992 NAR bytes**. That is an example, not a fixed cost per generation. On the 431 MiB checkpoint, sources and build tools brought used guest disk space from 321,929,216 to 1,617,379,328 bytes (an additional **1,295,450,112 bytes**; 1,288,196,096 on the 467 MiB checkpoint) on the expanded test disk; they are not included in the base-image minimum. The automatically sized base image has slightly less free space than before: 61,861,888 instead of 69,570,560 bytes available at first boot. On the 365 MiB checkpoint, 54,448,128 bytes are available at first boot, and the online test's sources, tools and the guest-built native helpers (util-linux, systemd-minimal, erofs-utils and composefs, which inherit this configuration's overlay and so are not in the binary cache) brought used space from 270,077,952 to 2,316,640,256 bytes (an additional **2,046,562,304 bytes**) on the disposable +8 GiB test disk.

## Boot path (no initrd)

The image boots without an initramfs. The kernel has ext4, virtio-blk/PCI, devtmpfs, loop, erofs and overlayfs built in, so SYSLINUX loads only the `bzImage` and the kernel mounts `root=/dev/vda1` (read-only, `rootfstype=ext4`) and runs the generation's `init`. With `boot.initrd.enable = false`, NixOS makes that `init` its stock bash stage 2: it remounts `/` read-write, mounts `/proc`, `/sys`, `/dev` and `/run`, and runs the activation script. The activation's `etc` step is NixOS's own path for a system started without an initrd (also used by `nixos-enter`): it mounts the generation's `etc-metadata.erofs` under `/run/nixos-etc-metadata.*` and the persistent `/.rw-etc/upper` overlay on `/etc`, before systemd starts. `switch-to-configuration` swaps that overlay as on an initrd-booted system. Editing `/etc` therefore works as before, and edits persist across reboots and generations.

What changes, and what the checks show:

- **No root fsck at boot.** The initrd used to run `systemd-fsck` on the root before mounting it. Here the kernel mounts it before any userspace runs, and stage 2 makes it read-write before systemd, so `systemd-fsck-root` does not run. ext4's journal still protects metadata: after an unclean shutdown the kernel replays it at mount. In a hard-poweroff test (QEMU killed during a write loop with an open, unlinked file; not part of the committed checks), the next boot logged `recovery required on readonly filesystem`, `1 orphan inode deleted` and `recovery complete`, reached `running` and kept the `/etc` edit. A full `e2fsck` needs the disk offline, for example from the host. After a clean poweroff, the checks still assert that no boot replays a journal or cleans up orphans.
- **The root device is named by the kernel.** `fileSystems."/".device` is `/dev/vda1`: without an initrd, labels (`/dev/disk/by-label/...`) cannot be resolved. An assertion rejects such a device while the initrd is off. `df` and `/proc/mounts` show the root as `/dev/root`; `resize2fs /dev/vda1` still recognizes it as the mounted root.
- **`boot.initrd.systemd.enable` stays at the perlless default.** It has no effect without an initrd (the systemd initrd module depends on `boot.initrd.enable`), but `etc-activation.nix` requires it for the `/etc` overlay. The requirement exists so that `/etc` is mounted before anything uses it, and stage 2 does that here. The checks assert that `/etc` is an overlay with the persistent upper directory, that a file written to `/etc` survives a reboot, that the kernel command line has `root=/dev/vda1`, and that no generation has an initrd or an `INITRD` line, including the generation rebuilt in the guest.

Removing the initrd took 11,433,376 bytes from the closure, and the system toplevel shrank by 176,872 bytes, because its `init` is now the stage-2 script, not a copy of the systemd binary plus `prepare-root`. Each generation's `/boot` copy of the initrd also disappears: `/boot` uses 3,641,344 instead of 15,077,376 bytes. Since `make-disk-image` sizes the disk from the store contents alone, the raw image shrank by 11 MiB, and free space at first boot rose from 49,303,552 to 62,844,928 bytes. For musl, these figures are 10,523,440 bytes (initrd), 183,944 bytes (toplevel), 14,168,064 to 3,641,344 bytes (`/boot`) and 44,666,880 to 56,053,760 bytes (free). Boots 2 and 3 of the checks, including their probes, take 8 to 10 s instead of 12 s with the initrd (the earlier online log).

## What is retained

- NixOS's normal system closure and store hashes: no installed store paths are altered or pruned.
- Writable ext4 `/`, persistent Nix database and system generations.
- NixOS's extlinux generation builder (patched only so that a generation without an initrd gets no `INITRD` line), plus a small syslinux BIOS installer.
- Static, stripped, LTO Nix from `nix-tiny`, with systemd daemon units and a BusyBox sandbox shell.
- systemd PID 1, journald, udev, login, PAM/security wrappers, DHCP and IP routing, including iproute2's libbpf/libelf BPF loader.
- NixOS's perlless profile: userborn and an editable, persistent `/etc` overlay, mounted by stage 2 instead of an initrd.
- The pinned kernel, with built-in virtio block/network, ext4 and the features NixOS needs.

Optional systemd subsystems, SSH, X11 integration, elfutils's debuginfod client (and with it curl, OpenSSL and Kerberos), dbus AppArmor support, the nscd daemon (there are no NSS modules to load), hardware vendor tables, archive/FUSE population in e2fsprogs, shadow's libbsd and tcb support and some default PATH utilities are omitted. The VM is **headless**: `console.enable = false` removes the virtual-console keymap and font setup (`kbd`, `systemd-vconsole-setup`, `/etc/vconsole.conf`, `/etc/kbd`; systemd is built without vconsole), while a backport of upstream's getty fix keeps the stock serial and VT gettys and the serial autologin. The VGA text console still works with the kernel's built-in US keymap and font, but `loadkeys`/`setfont` and `console.keyMap`/`console.font` have no effect. So are systemd tools, daemons and data nothing in this system references (`bootctl`, `systemd-sysext`/`confext`/`dissect`/`vpick`/`mstack`, `varlinkctl`, `systemd-cgtop`/`cgls`/`delta`/`escape`/`path`/`id128`, `systemd-socket-activate`, the nsresourced/mountfsd/storagetm/network-generator/socket-proxyd/report/battery-check daemons, the journal message catalog and polkit rules), e2fsprogs's forensic tools (`debugfs`, `e2image`, `dumpe2fs`, `e4defrag`, `badblocks`, `e4crypt`, `e2undo`, `filefrag`, `logsave`, `mklost+found`; so `mke2fs -c`/`e2fsck -c` bad-block scans are unavailable), and the `/sbin` and `/lib` links of `/run/current-system/sw`. shadow keeps `login`, `nologin`, `passwd`, `chsh`, `newgrp`/`sg`, `newuidmap`/`newgidmap` and the imperative `useradd`/`usermod`/`userdel`, `groupadd`/`groupmod`/`groupdel` and `chpasswd`; its root-only consistency, migration and aging tools (`pwck`, `grpck`, `pwconv`, `pwunconv`, `grpconv`, `grpunconv`, `vipw`, `vigr`, `newusers`, `chgpasswd`, `gpasswd`, `groupmems`, `chage`, `chfn`, `expiry`, `faillog`, `logoutd`, `getsubids`) are removed. The kernel's `System.map` is in its `dev` output, next to `vmlinux`, not in the system closure. Packages explicitly added through `environment.systemPackages` are still installed; the configuration does not force away future package additions.

## Measurements

Every retained step below passed the three-boot build/switch/rollback test. Later steps also passed the offline `nix-shell --pure` smoke test.

| Checkpoint | Raw disk bytes |
|---|---:|
| Stock minimal NixOS, stock kernel and GRUB | 1,494,220,800 |
| Minimal Python for rebuild, extlinux, optional tools off | 1,209,008,128 |
| Small kernel and perlless profile | 837,812,224 |
| Nix without ICU | 795,869,184 |
| Global slim systemd | 721,420,288 |
| dbus uses the same systemd | 692,060,160 |
| xz initrd | 689,963,008 |
| Retain rebuilt packages' man outputs to avoid recompiling them in the guest | 708,837,376 |
| Static Nix from nix-tiny | 660,602,880 |
| No OpenSSH client | 649,068,544 |
| systemdMinimal flags, with NixOS-required features retained | 624,951,296 |
| Minimal util-linux and no lastlog | 602,931,200 |
| No dbus X11 / su X-auth | 592,445,440 |
| No hardware database | 567,279,616 |
| No initrd bsod/qrencode | 567,279,616 |
| Lean coreutils | 552,599,552 |
| Optional PATH tools and locale archive removed | 527,433,728 |
| e2fsprogs without archive/FUSE support | 521,142,272 |
| Remove build-only propagated kernel headers from security wrappers | 502,267,904 |
| Use one util-linux bin provider in both systemd manager and generator PATHs | 489,684,992 |
| iproute2's elfutils without debuginfod; dbus without AppArmor; systemd/dbus man outputs not installed | 454,033,408 |
| No nscd | 451,936,256 |
| Panel3 batch: PATH-only gawk/procps/iputils, bash completion, shutdown ramfs, p11-kit trust source, unused pam_systemd_loadkey | 419,430,400 |
| No initrd: the kernel mounts `root=/dev/vda1`, stage 2 mounts the `/etc` overlay | 407,896,064 |
| Batch 2: one coreutils, PATH pass 3, shadow without libbsd/tcb, systemd and e2fsprogs file diets, no `sw/lib`/`sw/sbin`, coreutils-only udev PATH | 382,730,240 |
| Batch 3: `System.map` in the kernel's dev output, shadow tool diet, headless console without kbd/vconsole | **362,807,296** |

The wrapper-header change removes 7,326,856 closure bytes and saves 18 MiB in the raw image. All 10 wrapper binaries are byte-for-byte identical; only build-only dependency metadata changes. Removing bsod saved 120,784 closure bytes but did not cross a raw-image rounding boundary. Dropping debuginfod removes 12 paths (OpenSSL, curl, Kerberos, libssh2, nghttp2/3, ngtcp2, libpsl, publicsuffix, brotli, keyutils, json-c); with libapparmor and the two man outputs the closure goes from 265,329,360 to 246,596,856 bytes, and nsncd brings it to 245,051,608. The man outputs leave through `meta.outputsToInstall`, which is not part of any derivation, so systemd and dbus keep their store paths. elfutils is overridden only for iproute2: a global elfutils, or any further util-linux change, rebuilds GHC, LLVM and rustc through the build tools (observed when removing util-linux's unused SQLite input, which was reverted). Do not interpret raw disk reductions as equal to NAR reductions: ext4 allocation, inode budgeting and boot copies contribute too.

Batch 2 took the closure from 221,647,536 to 212,585,376 bytes (308 to 295 paths) and the raw disk from 407,896,064 to 382,730,240 bytes. By step: system-path's `coreutils-full` is now the bootstrap coreutils every unit already uses (it was a second, identical build with its own gmp; -2,589,656); `libcap` (with the 2 MiB Go `captree`), `patch` with `ed`, `gzip` and the `zstd`/`xz`/`attr` command-line tools leave PATH (-3,531,632; their libraries stay, and kbd decompresses keymaps through the libraries on its RUNPATH, which the gate checks by reloading the console keymap on every boot); shadow without libbsd and tcb (-430,304); the systemd file diet (-1,722,800; `systemd-creds`, `systemd-factory-reset`, `systemd-validatefs` and `systemd-ssh-proxy` stay because enabled or linked units or `/etc/ssh/ssh_config` refer to them, and `journalctl --update-catalog` succeeds with no catalog); the e2fsprogs tools (-596,792); no `/lib` and `/sbin` links in system-path, enforced by an assertion (-113,240 NAR, mostly ext4 blocks for long symlinks); udev's PATH reduced to coreutils, after a census showed no rule needs PATH and the gate checks the udevd journal for programs it could not run on every boot (-77,736). Removing the `.py` sources of the rebuild Python was falsified: python3Minimal ships no bytecode at all. Bash's loadable builtins and pcre2 could not be removed from this glibc variant without a world rebuild (bash) or redirecting every unit's PATH (grep is the bootstrap stdenv's); the musl candidate drops both.

Batch 3 took the closure from 212,585,376 to 206,232,688 bytes (295 to 289 paths) and the raw disk from 382,730,240 to 362,807,296 bytes. By step (NAR / raw): `System.map` moves to the kernel's dev output (-2,228,152 / -2,097,152); the shadow tool diet (-1,144,368 / -2,097,152; see [`../nixos-real`](../nixos-real/README.md) for the census: the `useradd` family stays, so the proposed eight-tool allowlist was falsified); the headless console (-2,980,168 / -15,728,640; less than with an initrd, which also carried a keymap copy). Disabling D-Bus in the initrd does not apply: there is no initrd. ncurses's `tic`/`infocmp` move out only in the musl candidate (see below).

`nix-build --arg ext4BlockSize 1024` is an **opt-in 1 KiB-block root filesystem** (the default stays 4096). make-disk-image hardcodes 4 KiB blocks for both `mkfs.ext4 -b` and its automatic sizing; `default.nix` patches both, and keeps the sizing rule's 8 KiB budget per inode, which provides most of the image's free space. With the stock rule (2 blocks per inode, i.e. 2 KiB at 1 KiB blocks), the image shrank by a further ~107 MB but had 0 bytes available for non-root users at first boot, and the sandboxed build in the check failed with `No space left on device`: that variant is falsified. With the budget kept (details measured on the initrd variant in [`../nixos-real`](../nixos-real/README.md)), at the final checkpoint the image is 339,738,624 instead of 362,807,296 bytes (musl: 265,289,728 instead of 286,261,248), with more free blocks than the 4 KiB image (83,747,840 vs 76,554,240 bytes; musl 74,896,384 vs 64,872,448). It passes the offline three-boot check on all four candidates (extlinux boots from 1 KiB-block ext4; switch, reboot and rollback work), but it is not the default: the five-boot online check (growing the filesystem with `resize2fs`, building a toolchain on it) has not been run on it, and build throughput on small blocks is unmeasured.

Hypotheses, procedures, failures and judgments are tracked with [`hyp`](../hyp/): start with `hyp show H-8722a365` or `hyp list --tag nixos-real`. Unimplemented possibilities are not reported as measured wins. The siraben [ISO minimization gist](https://gist.github.com/siraben/a8fce9912891d85e1ec3cf74081ba4f6) supplied useful dependency trims, but its no-Nix/no-switch/no-network ISO is not our acceptance target or size benchmark.

## Tests and open experiments

`check.py` boots a disposable writable image three times. It verifies store contents, that `ip` loads libbpf/libelf, files-based user and group lookups, password authentication (an unprivileged `su` succeeds only with the right password, `passwd` refuses a wrong current password and changes it with the right one, and the old password then fails), a non-root sandboxed daemon build, an offline pure `nix-shell` using a cache dependency, switching to a system that adds `hello`, the generation menu, rebooting into that system, rollback and rebooting into generation 1. At the end of every boot it also asserts that udevd logged no program it failed to run, and the headless console contract: `serial-getty@ttyS0` (with root autologin) and `getty@tty1` are active, and there is no `systemd-vconsole-setup` unit, `/etc/vconsole.conf`, `/etc/kbd` or `kbd` store path. (Before batch 3 it reloaded the console keymap instead.) The first boot also runs `tput` and `clear` for the `vt220`, `linux` and `xterm-256color` terminfo entries. It also checks the initrd-less boot: `root=/dev/vda1` on the kernel command line, no initrd and no `INITRD` menu line for any generation, `/etc` as an overlay on the persistent upper directory, and an `/etc` edit that survives two reboots. Its optional online mode (`check-online.sh`; `NIXOS_REAL_MUSL=true` selects the musl candidate for every build) waits up to 90 s for the DHCP route and DNS, then installs the pinned channel, runs `nix-shell -p hello`, compiles and runs a C program in that shell, rebuilds edited configuration and boots the locally built generation.

`nix-build --arg musl true` builds the **experimental glibc-free candidate**: NixOS evaluated by `nixos/lib/eval-config.nix` with a genuine `x86_64-unknown-linux-musl` host platform (stdenv `x86_64-unknown-linux-musl-gcc`, libc musl 1.2.5); merely changing `hostPlatform` inside `pkgs.nixos` would leave the original glibc package set in place. It is a **286,261,248-byte (273 MiB) raw disk** with a **150,382,088-byte NAR closure** (287 paths), against 362,807,296 and 206,232,688 bytes for the default; it boots without an initrd as well (before batch 3 it was 306,184,192 and 156,879,776 bytes; batch 3, NAR / raw: `System.map` -2,228,152 / -2,097,152, shadow -1,100,760 / -2,097,152, headless console -2,984,136 / -15,728,640, and ncurses's `tic`, `captoinfo`, `infotocap` and `infocmp` in its dev output -184,640 / 0, with `clear`, `reset`, `tabs`, `tput`, `tset` and the terminfo database kept; before batch 2 it was 328,204,288 and 164,483,248 bytes, and 339,738,624 and 175,185,616 bytes with an initrd). Beyond the default's batch-2 changes, it drops bash's loadable builtins from both target bash builds and builds grep without PCRE and less with POSIX regexes, so pcre2 (2,121,528 bytes) leaves: **`grep -P` is not available in the musl candidate** (POSIX `grep -G`/`-E`/`-F` are), a deliberate trade-off that `git revert` of its commit undoes. An ELF audit of every closure file (659 ELF objects, `readelf -lV`) finds no glibc store path, no `ld-linux` interpreter and no `GLIBC_` symbol version; with an initrd, its 121 decompressed ELF objects passed the same audit. It passes the offline check and the full five-boot online check, including the password tests below. It is not the default: it needs more local compilation, and upstream binary caches do not carry its packages. Full stripping was split off as a separate experiment. `hyp show H-e517804e` has the details.

What tied the default to glibc, and how the candidate handles it:

| Component | Glibc requirement in the default | In the musl candidate |
|---|---|---|
| `nixos-rebuild` (Python) | glibc Python, plus native glibc Bash in the wrapper shebang | musl `python3Minimal`; the wrapper uses the target's `makeWrapper` and so a musl Bash |
| `switch-to-configuration` (Rust; libdbus, libgcc_s) | glibc ELF, `GLIBC_2.39` | cross-built Rust against musl |
| `nixos-init` (Rust: `pkgs/by-name/ni/nixos-init` is `buildRustPackage`, not C++; libgcc_s) | glibc ELF, `GLIBC_2.39` | cross-built Rust against musl |
| activation `PATH`: `getent`, glibc `bin` (`ldd`, `locale`, `getconf`) | `stdenv.cc.libc` and glibc's `getent` | musl's `bin` and NetBSD `getent` |
| `LOCALE_ARCHIVE` (`glibc-locales`, C.UTF-8) | locale archive for glibc | none: `glibcLocales` is null on musl |
| shadow (calls glibc's `nscd -i`) | path reference to glibc `bin` | musl shadow (no nscd) |
| syslinux `extlinux` installer | glibc ELF | the target build. Its Makefiles hardcode `gcc`; the target toolchain is named, and only the EFI wrapper, which runs at build time, uses `CC_FOR_BUILD` |
| systemd's dlopen of libmount/kmod/PAM | glibc searches the calling library's RUNPATH | musl searches only the program's, so programs get libsystemd-shared's RUNPATH (the former initrd froze mounting `/run` without it) |

Glibc's `unsecvars.h` is still read from native glibc sources by the setuid-wrapper build; it is a build-time header only. A local rebuild in the candidate guest keeps ordinary `nix-shell -p` semantics. `<nixpkgs>` is the native package set, so `nix-shell -p hello` fetches the stock glibc `gcc`, `glibc` and `hello` from cache.nixos.org (49 paths, 405.6 MiB unpacked). Those are later SDK downloads, not part of the initial glibc-free system. Rebuilding the edited configuration in the guest kept the musl platform and built 14 small derivations. During the online test, sources and tools brought used guest space from 259,170,304 to 1,490,223,104 bytes (an additional **1,231,052,800 bytes**). musl `libcap` is built without its optional Go bindings: their `captree` binary referenced the native `tzdata`, a second 2,129,904-byte copy that the glibc ELF audit cannot detect. Removing it took the candidate from 390,070,272 to 370,147,328 bytes raw and from 189,981,928 to 185,742,760 bytes NAR.

Further possibilities include tighter ext4 sizing, full stripping and eliminating additional unused library dependencies. A two-model, two-pass panel added nine more experiments, including removing leaked wrapper headers, deduplicating util-linux and boot payloads, and trimming the rebuild-only Python. `hyp list --tag panel` shows their status. The wrapper-header experiment and the refined two-PATH util-linux experiment are now supported. The manager-PATH-only attempt was falsified: the generator PATH kept the duplicate provider. Remaining proposals still need their own measured results. Keep the required shell/build/switch/boot behavior as the gate for each change.

## Files

| File | Purpose |
|---|---|
| `configuration.nix` | NixOS configuration and package reductions; ships editable copies of its sources |
| `default.nix` | Native NixOS disk builder, generation-2 test cache and check derivation |
| `kernel.nix`, `kernel.config` | Small NixOS-compatible kernel, all needed drivers built in |
| `nix-static.nix`, `nix-tiny-nix.nix`, `source/nix-no-brotli.patch` | Self-contained copy of the static Nix build and NixOS daemon packaging |
| `musl.nix` | Experimental glibc-free musl target (target-only package fixes) |
| `check.py`, `check-online.sh`, `nix-demo.nix`, `source/shell-probe.nix` | Offline and networked regression checks |
| `pin.nix`, `justfile` | Pinned package set and build/test/run commands |
