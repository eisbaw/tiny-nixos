# Generation 1 of a minimal but real NixOS: persistent ext4 root, extlinux with generations,
# nix-daemon and nixos-rebuild. It ships itself as /etc/nixos/configuration.nix (see below).
{ config, options, lib, pkgs, modulesPath, ... }:
let
  # With a cross target (musl.nix), the overlay below must change only the target's packages.
  # Overlays apply to every stage, so it would otherwise also rebuild native build tools
  # (util-linux, and erofs-utils and composefs for /etc through it) that the binary cache
  # has; a local nixos-rebuild then compiles and tests them in the guest.
  crossTarget = options.nixpkgs.hostPlatform.isDefined
    && config.nixpkgs.hostPlatform.config != config.nixpkgs.buildPlatform.config;
  forTarget = prev: attrs:
    if crossTarget && prev.stdenv.hostPlatform.config != config.nixpkgs.hostPlatform.config then { } else attrs;
  # Native tools, without this module's overlays (also works when the target is musl).
  tools = import pkgs.path { localSystem = pkgs.stdenv.buildPlatform; };
  # The stock extlinux builder skips any generation without $path/initrd and always writes
  # an INITRD line (extlinux-conf-builder.sh: addEntry). Patch only those three lines, so a
  # generation gets INITRD exactly when it has one: initrd-less generations boot, and older
  # generations that still carry an initrd keep booting with theirs.
  extlinuxBuilderSrc = pkgs.runCommand "extlinux-conf-builder.sh" { } ''
    substitute ${/. + modulesPath + "/system/boot/loader/generic-extlinux-compatible/extlinux-conf-builder.sh"} $out \
      --replace-fail 'if ! test -e $path/kernel -a -e $path/initrd; then' 'if ! test -e $path/kernel; then' \
      --replace-fail 'copyToKernelsDir "$path/initrd"; initrd=$result' 'initrd=; if test -e $path/initrd; then copyToKernelsDir "$path/initrd"; initrd=$result; fi' \
      --replace-fail 'echo "  INITRD ../nixos/$(basename $initrd)"' 'if [ -n "$initrd" ]; then echo "  INITRD ../nixos/$(basename $initrd)"; fi'
  '';
  extlinuxBuilder = pkgs.replaceVarsWith {
    name = "extlinux-conf-builder.sh";
    src = extlinuxBuilderSrc;
    isExecutable = true;
    replacements = {
      path = lib.makeBinPath [ pkgs.coreutils pkgs.gnused pkgs.gnugrep ];
      inherit (pkgs) bash;
    };
  };
  rootDevice = config.fileSystems."/".device;
  # Only the syslinux pieces BIOS boot needs; the whole package pulls in Perl and mtools.
  syslinuxBios = pkgs.runCommand "syslinux-bios" { nativeBuildInputs = [ pkgs.removeReferencesTo ]; } ''
    mkdir -p $out/bin $out/share
    cp ${pkgs.syslinux}/bin/extlinux $out/bin/
    remove-references-to -t ${pkgs.syslinux} $out/bin/extlinux
    cp ${pkgs.syslinux}/share/syslinux/{altmbr.bin,menu.c32,libutil.c32,libcom32.c32} $out/share/
  '';
in
{
  # perlless: userborn for users and an overlay-mounted /etc instead of the Perl activation
  # scripts; it also asserts that nothing in the system depends on Perl.
  disabledModules = [ "config/system-path.nix" "security/wrappers/default.nix" "services/ttys/getty.nix" ];
  imports = [
    # Backport nixpkgs b9ce8900b0 "nixos/getty: do not conditionalize on console" (#480686,
    # after the 26.05 branch-off; also in ../iso-baseline/pin-compat.nix). The pinned getty
    # module sits under `mkIf config.console.enable`, so console.enable = false (below) would
    # drop every getty unit, including the serial autologin. Evaluating the pinned module as
    # if console.enable were true is exactly that upstream change; it reads no other console.*.
    (args@{ config, lib, pkgs, ... }: import (modulesPath + "/services/ttys/getty.nix")
      (args // { config = config // { console = config.console // { enable = true; }; }; }))
    (modulesPath + "/profiles/minimal.nix")
    (modulesPath + "/profiles/perlless.nix")
    # Keep the stock wrapper C code, permissions and activation logic. pkgsStatic promotes
    # buildInputs to propagatedBuildInputs, leaking kernel headers into the runtime closure.
    # Filter only that build-only reference after fixup, before NAR registration.
    (args@{ pkgs, ... }: import (modulesPath + "/security/wrappers/default.nix") (args // {
      pkgs = pkgs // {
        pkgsStatic = pkgs.pkgsStatic // {
          callPackage = file: callArgs: (pkgs.pkgsStatic.callPackage file callArgs).overrideAttrs (p: {
            postFixup = (p.postFixup or "") + ''
              refs=$out/nix-support/propagated-build-inputs
              if [ -f "$refs" ]; then
                awk -v skip="${pkgs.pkgsStatic.linuxHeaders}" '{ for (i=1; i<=NF; i++) if ($i != skip) print $i }' "$refs" > "$refs.tmp"
                mv "$refs.tmp" "$refs"
              fi
            '';
          });
        };
      };
    }))
    # Reuse the stock system-path module, changing only its default PATH utilities.
    # Do not force environment.systemPackages: later rebuilds must still be able to add
    # packages, and NixOS must retain its generated nixos-rebuild and Nix tools.
    (args@{ config, pkgs, ... }: let stock = import (modulesPath + "/config/system-path.nix") (args // {
      # PATH-only utilities with no other closure referrer (verified by referrer census
      # and the boot gates): gawk, procps and iputils serve interactive admin only.
      # less stays: systemctl may still exec a pager found through PATH, a lookup a
      # store-reference census cannot see. libcap (capsh, setcap, and captree, a 2 MiB Go
      # binary), patch (+ ed), gzip and the zstd/xz/attr command-line tools: no unit, unit
      # script, activation script, /etc file or gate invokes them. Their libraries stay
      # (kmod, elfutils and coreutils link them directly).
      # Only this module's copy of the attrs: a global libcap override would rebuild systemd.
      # hostname stays: the dhcpcd hostname hook runs it through PATH.
      pkgs = pkgs // lib.genAttrs [ "curl" "netcat" "gnutar" "bzip2" "cpio" "diffutils"
        "which" "time" "mkpasswd" "getconf" "gawk" "procps" "iputils"
        "libcap" "gnupatch" "zstd" "xz" "gzip" "attr" ] (_: pkgs.emptyDirectory);
    });
    # Do not link /sbin (it mirrors /bin; nothing puts sw/sbin on PATH) or /lib (shared-library
    # and systemd/udev/tmpfiles/PAM-module symlinks the system reads from their own store paths;
    # system.nssModules is empty, and LOCALE_ARCHIVE's sw/lib/locale never existed here because
    # i18n.supportedLocales = [ ]). No unit, script or /etc file names sw/sbin or other sw/lib paths.
    # The FHS dirs below them, like /lib/gtk-3.0, stay listed and link nothing.
    unlinked = [ "/lib" "/sbin" ];
    in
      assert lib.all (d: lib.elem d stock.config.environment.pathsToLink) unlinked;
      stock // { config = stock.config // {
        environment = stock.config.environment // {
          pathsToLink = lib.subtractLists unlinked stock.config.environment.pathsToLink;
        };
        assertions = [ {
          assertion = lib.elem "/bin" config.environment.pathsToLink
            && !lib.any (d: lib.elem d config.environment.pathsToLink) unlinked;
          message = "environment.pathsToLink must keep /bin and not link /lib or /sbin: ${toString config.environment.pathsToLink}";
        } ];
      }; })
  ];
  i18n.defaultLocale = "C.UTF-8";
  i18n.supportedLocales = lib.mkForce [ ];

  system.stateVersion = "26.05";

  # Boot loader: NixOS's extlinux module (a bash builder that writes one menu entry per
  # generation) instead of GRUB, whose installer needs Perl. Syslinux reads that menu; its
  # BIOS boot code is installed only on --install-bootloader, as GRUB would be.
  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible.enable = true;
  boot.loader.timeout = 1;
  system.build.installBootLoader = lib.mkForce (pkgs.writeScript "install-extlinux" ''
    #!${pkgs.runtimeShell}
    set -e
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.gnused ]}
    ${extlinuxBuilder} -g 20 -t 1 -c "$@"
    sed -i '1i SERIAL 0 115200\nUI menu.c32' /boot/extlinux/extlinux.conf
    if [ "''${NIXOS_INSTALL_BOOTLOADER-}" = 1 ]; then
      cp ${syslinuxBios}/share/*.c32 /boot/extlinux/
      ${syslinuxBios}/bin/extlinux --install /boot/extlinux
      # altmbr.bin boots the partition whose number is stored in byte 0x1b7.
      dd if=${syslinuxBios}/share/altmbr.bin of=/dev/vda bs=439 count=1 conv=notrunc
      printf '\001' | dd of=/dev/vda bs=1 seek=439 count=1 conv=notrunc
    fi
  '');
  # A small kernel with every driver built in, instead of the 144 MiB stock modules tree.
  boot.kernelPackages = pkgs.linuxPackagesFor (import ./kernel.nix { inherit pkgs; });
  # No initramfs: the kernel (ext4, virtio-blk, erofs, overlayfs, loop all built in) mounts
  # the root itself, read-only, and execs the generation's init: the stock bash stage-2
  # (top-level.nix uses it whenever boot.initrd.enable is false). Stage 2 remounts / rw,
  # mounts /proc, /sys, /dev, /run, and runs the activation script, whose etc snippet
  # (etc.nix, "called directly without an initrd") mounts the generation's etc metadata
  # image and the persistent /.rw-etc overlay on /etc before systemd starts. Every later
  # switch-to-configuration swaps that overlay exactly as on an initrd-booted system.
  # There is no fsck of the root: it is mounted before userspace runs, and stage 2
  # remounts it rw before systemd (so systemd-fsck-root is skipped). After an unclean
  # shutdown the kernel replays the ext4 journal at mount, as stage 1 would have.
  boot.initrd.enable = false;
  # The kernel resolves only device paths (and PARTUUID), not labels: the root is the
  # first partition of the first virtio disk, as make-disk-image's legacy layout creates.
  fileSystems."/" = { device = "/dev/vda1"; fsType = "ext4"; };
  boot.kernelParams = [ "console=ttyS0,115200" "root=${rootDevice}" "rootfstype=${config.fileSystems."/".fsType}" ];
  assertions = [ {
    assertion = lib.hasPrefix "/dev/" rootDevice && !lib.hasPrefix "/dev/disk/" rootDevice;
    message = "without an initrd, fileSystems.\"/\".device must be a kernel device name, not ${rootDevice}";
  } ];
  # boot.initrd.systemd.enable keeps the perlless default (true). It is inert here (the
  # systemd initrd module is mkIf boot.initrd.enable), but etc-activation.nix asserts it for
  # system.etc.overlay: the guarantee it stands for, /etc mounted before anything reads it,
  # is given above by the stage-2 activation instead. The gate checks the /etc overlay.

  # Tools and services a headless VM doesn't need. nixos-rebuild and nixos-version stay.
  security.sudo.enable = false;
  programs.nano.enable = false;
  programs.bash.completion.enable = false; # interactive-only tab-completion data
  # A plain virtio ext4 root needs no pivot back into an initramfs at shutdown;
  # systemd-shutdown's own remount-ro suffices. The boot gate asserts clean ext4
  # journals (no recovery/orphan messages) after every reboot this image performs.
  systemd.shutdownRamfs.enable = false;
  programs.fuse.enable = false;
  # NixOS always installs the OpenSSH client (programs.ssh has no enable switch). The guest
  # doesn't need one: --target-host deploys run ssh on the host side.
  programs.ssh.package = pkgs.runCommand "no-ssh-client" { } "mkdir $out";
  services.lvm.enable = false;
  boot.bcache.enable = false;
  boot.kexec.enable = false;
  fonts.fontconfig.enable = false;
  system.tools = {
    nixos-generate-config.enable = false;
    nixos-option.enable = false;
    nixos-install.enable = false;
    nixos-enter.enable = false;
    nixos-build-vms.enable = false;
  };
  systemd.coredump.enable = false;
  systemd.oomd.enable = false;
  # Reuse the provider already required by activation, not systemd's second minimal bin.
  systemd.managerEnvironment.PATH = lib.mkForce (lib.makeBinPath (
    config.system.fsPackages ++ [ pkgs.util-linux ]
    ++ lib.optional config.services.openssh.enable config.services.openssh.package
  ));
  # Generators have a separate PATH; leaving it unchanged retains the duplicate bin.
  systemd.generatorPath = lib.mkForce (
    config.system.fsPackages ++ [ pkgs.util-linux ]
    ++ lib.optional config.services.openssh.enable config.services.openssh.package
  );
  # udev's PATH (00-path.rules) is a symlink farm of coreutils, sed, grep, util-linux and
  # systemd, all in the closure anyway. No rule needs it: relative RUN/IMPORT{program} names
  # resolve in systemd's lib/udev, the others are absolute store paths, and the one shell RUN
  # (IPv6 privacy) only uses the echo builtin. coreutils stays for rules a rebuild may add.
  services.udev.path = lib.mkForce [ pkgs.coreutils ];
  security.pam.services.login.lastlog.enable = lib.mkForce false;
  security.pam.services.su.forwardXAuth = lib.mkForce false;
  services.timesyncd.enable = false; # not in this systemd
  # nscd exists to load system.nssModules for every process. The only one is systemd's lib,
  # which has no libnss_* (withNss = false), so lookups are files-only without the daemon.
  services.nscd.enable = false;
  system.nssModules = lib.mkForce [ ];
  # nixos-rebuild-ng only needs the Python standard library: run the normally built package
  # with python3Minimal (no ssl, sqlite, tkinter, ...) instead of the full python3.
  nixpkgs.overlays = [ (final: prev: forTarget prev {
    # systemd without the features a VM like this doesn't use. As an overlay, so dbus-broker
    # and the dhcpcd hostname hook (which use pkgs.systemd) get it too; NixOS's systemd module
    # reads these flags and leaves out the matching units.
    # meta.outputsToInstall is not part of the derivation, so the systemd and dbus store paths
    # stay the same. Only the man pages leave: system-path realizes every output a package
    # installs (even with documentation off), and no binary cache has these locally built ones,
    # so a guest rebuild would otherwise need them in the closure or recompile both.
    systemd = lib.addMetaAttrs { outputsToInstall = [ "out" ]; } ((prev.systemd.override {
      # systemdMinimal's feature set (pkgs/top-level/all-packages.nix), except what NixOS needs:
      # logind (the rebuild tool's DBus bindings require login1.Manager.xml), PAM
      # (user-sessions.service) and kmod. No vconsole: console.enable is off (see below).
      withAcl = false; withAnalyze = false; withApparmor = false; withAudit = false;
      withHwdb = false; # the matching NixOS hardware database is overridden below
      withQrencode = false; # only the QR-code error screen (systemd-bsod) uses it
      withCompression = false; withCoredump = false; withCryptsetup = false; withRepart = false;
      withDocumentation = false; withEfi = false; withFido2 = false; withGcrypt = false;
      withHostnamed = false; withHomed = false; withImportd = false; withLibBPF = false;
      withLibidn2 = false; withLocaled = false; withLogind = true; withMachined = false;
      withNetworkd = false; withNss = false; withOomd = false; withOpenSSL = false;
      withPCRE2 = false; withPam = true; withPolkit = false; withPortabled = false;
      withRemote = false; withResolved = false; withShellCompletions = false;
      withSysupdate = false; withSysusers = false; withTimedated = false; withTimesyncd = false;
      withTpm2Tss = false; withUserDb = false; withUkify = false; withBootloader = false;
      withPasswordQuality = false; withVmspawn = false; withLibarchive = false;
      withVConsole = false; withFirstboot = false; withKexectools = false;
      withLibseccomp = false; withNspawn = false;
      }).overrideAttrs (p: {
        # pam_systemd_loadkey.so is invoked only by systemd-cryptsetup, which is not
        # built here (withCryptsetup = false); no PAM stack in this VM loads it. The
        # generated /etc/pam.d of every generation is checked for it in the gate.
        #
        # The rest are tools, daemons and data no unit, generator, udev rule, dbus service,
        # initrd store path, script or gate of this system references (census of every
        # closure file, the linked upstream units and the initrd contents). Kept although
        # unused at runtime, because something shipped refers to them: systemd-creds
        # (systemd-creds.socket is enabled), systemd-factory-reset (initrd store path and
        # units), systemd-validatefs (linked template unit), systemd-ssh-proxy (Included by
        # /etc/ssh/ssh_config). Without catalog/, journal-catalog-update's
        # 'journalctl --update-catalog' reports "No items in catalog." and succeeds.
        # Plain rm: a systemd update that renames one of these must fail here, not linger.
        # Only the full package: systemdLibs and systemdMinimal are .override's of this one,
        # inherit this function and do not have these files (their derivations stay as they were).
        postInstall = (p.postInstall or "") + ''
          rm -f $out/lib/security/pam_systemd_loadkey.so
        '' + lib.optionalString (p.pname == "systemd") ''
          ( cd $out/bin && rm bootctl systemd-sysext systemd-confext systemd-dissect mount.ddi \
              systemd-vpick systemd-mute-console systemd-mstack mount.mstack systemd-pty-forward \
              varlinkctl systemd-cgtop systemd-cgls systemd-delta systemd-escape systemd-path \
              systemd-id128 systemd-socket-activate )
          ( cd $out/lib/systemd && rm systemd-nsresourced systemd-nsresourcework systemd-mountfsd \
              systemd-mountwork systemd-storagetm systemd-network-generator systemd-socket-proxyd \
              systemd-report systemd-battery-check && rm -r catalog )
          rm -r $out/share/polkit-1 # withPolkit = false: no polkit reads these rules/actions
        '';
      }));
    # The lean coreutils is already in the closure through systemd. final, not prev: user
    # overlays apply before the stdenv's own overrides, so prev.coreutils is a rebuild with
    # the final stdenv (and its own gmp), while final.coreutils is the bootstrap-stage4 build
    # that systemd and every unit already reference.
    coreutils-full = final.coreutils;
    host = prev.emptyDirectory; # optional bind DNS client, not networking/DHCP
    # libbsd only supplies readpassphrase(), for which shadow has its own fallback; tcb is
    # an alternative per-user shadow file layout. Users here live in /etc/shadow, written by
    # userborn and checked through PAM. One derivation, so su (shadow.su) follows.
    shadow = (prev.shadow.override { withLibbsd = false; withTcb = false; }).overrideAttrs (p: {
      # Account tools nothing here runs. Kept: login and nologin (getty, PAM), passwd, chsh,
      # newgrp/sg, newuidmap/newgidmap (the setuid wrappers and gettys reference these), and
      # the imperative user/group tools of a mutableUsers system (useradd/usermod/userdel,
      # groupadd/groupmod/groupdel, chpasswd; the gate runs some). userborn writes
      # /etc/passwd, group and shadow itself and execs none of them. The removed ones are
      # root-only consistency, migration and aging tools (no setuid wrapper exists for them):
      # pwck/grpck, pwconv/pwunconv/grpconv/grpunconv, vipw/vigr, newusers, chgpasswd,
      # gpasswd, groupmems, chage, chfn, expiry, faillog, logoutd, getsubids.
      # Plain rm: a shadow update that renames one must fail here, not linger. postFixup:
      # the sbin tools merge into bin/ only in the fixup phase, after postInstall.
      postFixup = (p.postFixup or "") + ''
        ( cd $out/bin && rm pwck grpck pwconv pwunconv grpconv grpunconv vipw vigr newusers \
            chgpasswd gpasswd groupmems chage chfn expiry faillog logoutd getsubids )
      '';
    });
    # network-interfaces.nix adds pkgs.iputils (ping) to corePackages; no unit, gate
    # or service in this VM invokes ping. Replacing the attr is enough because nothing
    # else in the tree references iputils (referrer census + pin grep).
    iputils = prev.emptyDirectory;
    # The full util-linux is used by mount/agetty, not just PATH. Retain systemdSupport
    # for the tmpfiles definitions collected by NixOS, but omit unused optional libraries.
    util-linux = prev.util-linux.override {
      cryptsetupSupport = false; nlsSupport = false; ncursesSupport = false;
      shadowSupport = false; translateManpages = false; pamSupport = false;
      withLastlog = false;
    };
    # ext4 maintenance needs neither archive-population nor FUSE mounting. libarchive
    # otherwise keeps OpenSSL and its optional codecs in the guest.
    e2fsprogs = (prev.e2fsprogs.override { withFuse = false; }).overrideAttrs (p: {
      buildInputs = builtins.filter (x: lib.getName x != "libarchive") p.buildInputs;
      configureFlags = map (f: if f == "--with-libarchive=direct" then "--without-libarchive" else f) p.configureFlags;
      # Forensic/maintenance tools no unit, script or gate runs. Kept: e2fsck/fsck.ext* (boot
      # fsck, also in the initrd), mke2fs/mkfs.ext* (systemd-makefs), tune2fs/e2label,
      # resize2fs (growing the root), chattr/lsattr, e2freefrag. Without badblocks, the
      # optional 'mke2fs -c' / 'e2fsck -c' bad-block scans are unavailable. postFixup: most
      # are installed to sbin/, which the fixup phase merges into bin/ only after postInstall.
      postFixup = (p.postFixup or "") + ''
        ( cd $bin/bin && rm debugfs e2image dumpe2fs e2mmpstatus e4defrag badblocks e4crypt \
            e2undo filefrag logsave mklost+found )
      '';
    });
    # ip's BPF loader needs libelf (directly and through libbpf), not libdebuginfod, the
    # debug-symbol download client that keeps curl, OpenSSL and Kerberos in the guest.
    # Scoped to iproute2: a global elfutils override would rebuild GHC (ShellCheck) and LLVM.
    # The pinned package adds pkg-config only with debuginfod, yet configure always needs it.
    iproute2 = let elfutils = (prev.elfutils.override { enableDebuginfod = false; }).overrideAttrs (p: {
      nativeBuildInputs = p.nativeBuildInputs ++ [ final.buildPackages.pkg-config ];
    }); in
      prev.iproute2.override { inherit elfutils; libbpf = prev.libbpf.override { inherit elfutils; }; };
    # libdbus otherwise links against (and keeps) the separate 20 MiB systemd-minimal.
    # AppArmor support only links libapparmor: security.apparmor and systemd's are off.
    dbus = lib.addMetaAttrs { outputsToInstall = [ "out" ]; }
      ((prev.dbus.override { systemdMinimal = final.systemd; x11Support = false; }).overrideAttrs (p: {
        buildInputs = builtins.filter (x: lib.getName x != "libapparmor") p.buildInputs;
        mesonFlags = map (f: if f == "-Dapparmor=enabled" then "-Dapparmor=disabled" else f) p.mesonFlags;
      }));
    nixos-rebuild-ng = lib.makeOverridable ({ nix ? final.nix }:
      let orig = tools.nixos-rebuild-ng.override { withShellFiles = false; }; in
      final.runCommand "nixos-rebuild-ng-${orig.version}" {
        # The target's makeWrapper: its wrapper script runs on the target, so its shebang
        # must be the target's shell (the native one would put glibc Bash in a musl guest).
        nativeBuildInputs = [ final.buildPackages.makeWrapper ];
        inherit (orig) meta;
      } ''
        mkdir -p $out/lib && cp -r ${orig}/${final.python3.sitePackages}/nixos_rebuild $out/lib/
        chmod -R u+w $out/lib && rm -r $out/lib/nixos_rebuild/__pycache__
        ${tools.python3Minimal}/bin/python3 -m compileall -q $out/lib
        makeWrapper ${final.python3Minimal}/bin/python3 $out/bin/nixos-rebuild \
          --add-flags "-m nixos_rebuild" --set PYTHONPATH $out/lib --set PYTHONNOUSERSITE true \
          --prefix PATH : ${lib.getBin nix}/bin
      '') { };
  }) ];

  # nix-tiny's single static, LTO-built Nix binary instead of the shared-library Nix (+ Boost).
  # It has no embedded sandbox shell, so builds get BusyBox's as /bin/sh.
  nix.package = import ./nix-static.nix { pkgs = tools; };
  nix.settings.sandbox-paths = [ "/bin/sh=${pkgs.busybox-sandbox-shell}/bin/busybox" ];

  # This configuration ships itself as editable files in /etc/nixos, where nixos-rebuild
  # looks for it. (Mode 0644 makes them real files; edits land in the persistent /etc
  # overlay layer, and the next generation carries the edited files.)
  environment.etc = lib.genAttrs (map (f: "nixos/${f}") [ "configuration.nix" "kernel.nix" "kernel.config"
    "nix-static.nix" "nix-tiny-nix.nix" "source/nix-no-brotli.patch" ])
    (f: { source = ./. + "/${lib.removePrefix "nixos/" f}"; mode = "0644"; })
    // { # Virtio devices do not need the large vendor/model hardware database.
      "udev/hwdb.bin".source = lib.mkForce (pkgs.writeText "empty-hwdb.bin" "");
      # Nothing in the closure consumes p11-kit; static Nix and curl use the CA bundle
      # in /etc/ssl/certs. Dropping the redundant p11-kit-format trust store keeps
      # HTTPS working; the online gate's substitution verifies it.
      "ssl/trust-source".enable = false;
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isMusl {
      # A local rebuild must retain the musl platform and strip overlay.
      "nixos/configuration.nix" = {
        text = ''{ imports = [ ./base-configuration.nix ./musl.nix ]; }'';
        mode = "0644";
      };
      "nixos/base-configuration.nix" = { source = ./configuration.nix; mode = "0644"; };
      "nixos/musl.nix" = { source = ./musl.nix; mode = "0644"; };
    };

  networking.hostName = "nixos";
  networking.firewall.enable = false;
  networking.dhcpcd.wait = "background";
  services.getty.autologinUser = "root";
  # Headless: serial console only. No keymap or font setup (systemd-vconsole-setup,
  # /etc/vconsole.conf, /etc/kbd) and no kbd package, so loadkeys/setfont are gone and the
  # VGA text console (kernel VT, getty@tty1) keeps the kernel's built-in US map and font.
  # The bashless and container profiles upstream make the same choice.
  console.enable = false;
  users.allowNoPasswordLogin = true;
}
