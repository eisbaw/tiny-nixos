# Minimal, rebuildable NixOS VM

A **373,293,056-byte (356 MiB) raw BIOS VM disk**, with a **215,673,280-byte uncompressed system closure** (290 paths) at the current tested checkpoint. This is a real NixOS installation on writable ext4, not an ISO or a pruned store projection. It has NixOS activation, a system profile, a boot menu with generations, `nix-shell`, sandboxed builds, switching and rollback.

The root filesystem and disk are **not compressed**. The initrd is xz-compressed, which is allowed in this experiment; the kernel uses the conventional self-compressed `bzImage` boot format. Free space and ext4 overhead are included in the raw disk size; source downloads and compiler toolchains are separate costs. These figures are not comparable to the other variants' compressed squashfs sizes.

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

The complete five-boot networked test passes on the **377 MiB checkpoint**: the pinned channel installs, `nix-shell -p hello --run hello` works, a C program compiles and runs inside that shell, `nixos-rebuild switch` builds and activates edited configuration, and the VM reboots into that locally built generation. The online stage also asserts a clean ext4 journal (no recovery or orphan messages) after every reboot, since the shutdown ramfs pivot is disabled for this plain virtio root. The earlier 400 MiB, 431 MiB, 467 MiB, 479 MiB and 497 MiB checkpoints also passed the online tests.

On the 497 MiB checkpoint, the small test generation added `hello` in **11 new store paths totaling 1,004,992 NAR bytes**. That is an example, not a fixed cost per generation. On the 431 MiB checkpoint, sources and build tools brought used guest disk space from 321,929,216 to 1,617,379,328 bytes (an additional **1,295,450,112 bytes**; 1,288,196,096 on the 467 MiB checkpoint) on the expanded test disk; they are not included in the base-image minimum. The automatically sized base image has slightly less free space than before: 61,861,888 instead of 69,570,560 bytes available at first boot. On the 377 MiB checkpoint, 42,872,832 bytes are available at first boot, and the online test's sources, tools and the guest-built native helpers (util-linux, systemd-minimal, erofs-utils and composefs, which inherit this configuration's overlay and so are not in the binary cache) brought used space from 292,978,688 to 2,340,417,536 bytes (an additional **2,047,438,848 bytes**) on the disposable +8 GiB test disk.

## What is retained

- NixOS's normal system closure and store hashes: no installed store paths are altered or pruned.
- Writable ext4 `/`, persistent Nix database and system generations.
- NixOS's extlinux generation builder, plus a small syslinux BIOS installer.
- Static, stripped, LTO Nix from `nix-tiny`, with systemd daemon units and a BusyBox sandbox shell.
- systemd PID 1, journald, udev, login, PAM/security wrappers, DHCP and IP routing, including iproute2's libbpf/libelf BPF loader.
- NixOS's perlless profile: userborn and an editable, persistent `/etc` overlay.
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
| Batch 2: one coreutils, PATH pass 3, shadow without libbsd/tcb, systemd and e2fsprogs file diets, no `sw/lib`/`sw/sbin`, coreutils-only udev PATH | 395,313,152 |
| Batch 3: no D-Bus in the initrd, `System.map` in the kernel's dev output, shadow tool diet, headless console without kbd/vconsole | **373,293,056** |

The wrapper-header change removes 7,326,856 closure bytes and saves 18 MiB in the raw image. All 10 wrapper binaries are byte-for-byte identical; only build-only dependency metadata changes. Removing bsod saved 120,784 closure bytes but did not cross a raw-image rounding boundary. Dropping debuginfod removes 12 paths (OpenSSL, curl, Kerberos, libssh2, nghttp2/3, ngtcp2, libpsl, publicsuffix, brotli, keyutils, json-c); with libapparmor and the two man outputs the closure goes from 265,329,360 to 246,596,856 bytes, and nsncd brings it to 245,051,608. The man outputs leave through `meta.outputsToInstall`, which is not part of any derivation, so systemd and dbus keep their store paths. elfutils is overridden only for iproute2: a global elfutils, or any further util-linux change, rebuilds GHC, LLVM and rustc through the build tools (observed when removing util-linux's unused SQLite input, which was reverted). Do not interpret raw disk reductions as equal to NAR reductions: ext4 allocation, inode budgeting and boot copies contribute too.

Batch 2 took the closure from 233,252,816 to 223,826,800 bytes (309 to 296 paths) and the raw disk from 419,430,400 to 395,313,152 bytes. By step: system-path's `coreutils-full` is now the bootstrap coreutils every unit already uses (it was a second, identical build with its own gmp; -2,589,640); `libcap` (with the 2 MiB Go `captree`), `patch` with `ed`, `gzip` and the `zstd`/`xz`/`attr` command-line tools leave PATH (-3,531,632; their libraries stay, and kbd decompresses keymaps through the libraries on its RUNPATH, which the gate checks by reloading the console keymap on every boot); shadow without libbsd and tcb (-490,352); the systemd file diet (-1,864,952; `systemd-creds`, `systemd-factory-reset`, `systemd-validatefs` and `systemd-ssh-proxy` stay because enabled or linked units, the initrd or `/etc/ssh/ssh_config` refer to them, and `journalctl --update-catalog` succeeds with no catalog); the e2fsprogs tools (-758,464); no `/lib` and `/sbin` links in system-path, enforced by an assertion (-113,240 NAR, mostly ext4 blocks for long symlinks); udev's PATH reduced to coreutils, after a census showed no rule needs PATH and the gate checks the udevd journal for programs it could not run on every boot (-77,736). Removing the `.py` sources of the rebuild Python was falsified: python3Minimal ships no bytecode at all. Bash's loadable builtins and pcre2 could not be removed from this glibc variant without a world rebuild (bash) or redirecting every unit's PATH (grep is the bootstrap stdenv's); the musl candidate drops both.

Batch 3 took the closure from 223,826,800 to 215,673,280 bytes (296 to 290 paths) and the raw disk from 395,313,152 to 373,293,056 bytes. By step (NAR / raw): `boot.initrd.systemd.dbus.enable = false` removes dbus-daemon, libdbus, expat and libsystemd.so.0 from stage 1 (initrd 11,069,024 to 9,970,836 bytes; -1,097,560 / -1,048,576); no initrd unit uses the bus, systemctl uses PID 1's private socket, and the boot journal only loses the `dbus.socket` lines. `System.map` moves to the kernel's dev output (-2,228,104 / -3,145,728). The shadow tool diet (-1,145,528 / -1,048,576): the setuid wrappers and gettys reference `login`, `passwd`, `chsh`, `newgrp`, `sg`, `newuidmap` and `newgidmap`, userborn runs no shadow tool, and the `useradd` family stays because it is the interface of mutable users (the gate's password test uses it), so the proposed eight-tool allowlist was falsified and only the other tools left. The headless console (-3,682,328 / -16,777,216; six paths: kbd and the generated console data); most of the raw saving is the inodes and blocks of kbd's thousands of small keymap and font files. Moving ncurses's `tic`/`infocmp` out of the runtime output would change ncurses for about 500 cached derivations here (full Python, LLVM through libedit, ...), so only the musl candidate does it.

`nix-build --arg ext4BlockSize 1024` is an **opt-in 1 KiB-block root filesystem** (the default stays 4096). make-disk-image hardcodes 4 KiB blocks for both `mkfs.ext4 -b` and its automatic sizing; `default.nix` patches both, and keeps the sizing rule's 8 KiB budget per inode, which provides most of the image's free space. With the stock rule (2 blocks per inode, i.e. 2 KiB at 1 KiB blocks), the image shrank by a further ~107 MB but had 0 bytes available for non-root users at first boot, and the sandboxed build in the check failed with `No space left on device`: that variant is falsified. With the budget kept, the image at the `System.map` checkpoint is 365,953,024 instead of 391,118,848 bytes (-25,165,824): used blocks drop from 314,556,416 to 281,453,568 bytes, free blocks grow from 75,513,856 to 83,450,880 bytes, and inode capacity goes from 95,232 to 89,056 (12,687 used). At the final checkpoint it is 350,224,384 instead of 373,293,056 bytes (musl: 273,678,336 instead of 294,649,856), with more free blocks than the 4 KiB image (74,826,752 vs 67,641,344 bytes; musl 62,180,352 vs 56,352,768). It passes the offline three-boot check on all four candidates (extlinux boots from 1 KiB-block ext4; switch, reboot and rollback work), but it is not the default: the five-boot online check (growing the filesystem with `resize2fs`, building a toolchain on it) has not been run on it, and build throughput on small blocks is unmeasured.

Hypotheses, procedures, failures and judgments are tracked with [`hyp`](../hyp/): start with `hyp show H-8722a365` or `hyp list --tag nixos-real`. Unimplemented possibilities are not reported as measured wins. The siraben [ISO minimization gist](https://gist.github.com/siraben/a8fce9912891d85e1ec3cf74081ba4f6) supplied useful dependency trims, but its no-Nix/no-switch/no-network ISO is not our acceptance target or size benchmark.

## Tests and open experiments

`check.py` boots a disposable writable image three times. It verifies store contents, that `ip` loads libbpf/libelf, files-based user and group lookups, password authentication (an unprivileged `su` succeeds only with the right password, `passwd` refuses a wrong current password and changes it with the right one, and the old password then fails), a non-root sandboxed daemon build, an offline pure `nix-shell` using a cache dependency, switching to a system that adds `hello`, the generation menu, rebooting into that system, rollback and rebooting into generation 1. At the end of every boot it also asserts that udevd logged no program it failed to run, and the headless console contract: `serial-getty@ttyS0` (with root autologin) and `getty@tty1` are active, and there is no `systemd-vconsole-setup` unit, `/etc/vconsole.conf`, `/etc/kbd` or `kbd` store path. (Before batch 3 it reloaded the console keymap instead.) The first boot also runs `tput` and `clear` for the `vt220`, `linux` and `xterm-256color` terminfo entries. Its optional online mode (`check-online.sh`; `NIXOS_REAL_MUSL=true` selects the musl candidate for every build) waits up to 90 s for the DHCP route and DNS, then installs the pinned channel, runs `nix-shell -p hello`, compiles and runs a C program in that shell, rebuilds edited configuration and boots the locally built generation.

`nix-build --arg musl true` builds the **experimental glibc-free candidate**: NixOS evaluated by `nixos/lib/eval-config.nix` with a genuine `x86_64-unknown-linux-musl` host platform (stdenv `x86_64-unknown-linux-musl-gcc`, libc musl 1.2.5); merely changing `hostPlatform` inside `pkgs.nixos` would leave the original glibc package set in place. It is a **294,649,856-byte (281 MiB) raw disk** with a **158,654,832-byte NAR closure** (288 paths), against 373,293,056 and 215,673,280 bytes for the default (it was 316,669,952 and 166,925,312 bytes before batch 3, and 339,738,624 and 175,185,616 bytes before batch 2). Batch 3 changes it as the default (NAR / raw: initrd D-Bus -1,087,888 / -1,048,576, `System.map` -2,228,240 / -2,097,152, shadow -1,100,520 / -2,097,152, headless console -3,645,336 / -15,728,640), and also moves ncurses's terminfo compiler and converters (`tic`, `captoinfo`, `infotocap`, `infocmp`) to its dev output (-208,496 / -1,048,576); `clear`, `reset`, `tabs`, `tput`, `tset` and the terminfo database stay, and `nix-shell -p ncurses.dev` provides the tools. An ELF audit of every closure file and of the decompressed initrd (660 + 92 ELF objects) finds no glibc store path, no `ld-linux` interpreter and no `GLIBC_` symbol version. Beyond the default's batch-2 changes, it drops bash's loadable builtins from both target bash builds and builds grep without PCRE and less with POSIX regexes, so pcre2 (2,121,528 bytes) leaves: **`grep -P` is not available in the musl candidate** (POSIX `grep -G`/`-E`/`-F` are), a deliberate trade-off that `git revert` of its commit undoes. It passes the offline check and the full five-boot online check, including the password tests below. It is not the default: it needs more local compilation, and upstream binary caches do not carry its packages. Full stripping was split off as a separate experiment. `hyp show H-e517804e` has the details.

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
| systemd's dlopen of libmount/kmod/PAM | glibc searches the calling library's RUNPATH | musl searches only the program's, so programs get libsystemd-shared's RUNPATH (the initrd otherwise froze mounting `/run`) |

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
