# Package overrides copied from ../nixos-real/configuration.nix (each variant folder is
# self-contained). Identical override text keeps the derivations identical, so the locally
# built util-linux, shadow, iproute2, ... of nixos-real are reused. Changed: systemd without
# kmod and vconsole (so systemd, dbus and dbus-broker are rebuilt). Left out: e2fsprogs (a container has
# no filesystems to check) and nixos-rebuild-ng (no rebuild tool here).
# forTarget: with a cross target (musl.nix), change only the target's packages.
{ lib, forTarget }:
(final: prev: forTarget prev {
  # systemd without the features a VM like this doesn't use. As an overlay, so dbus-broker
  # and the dhcpcd hostname hook (which use pkgs.systemd) get it too; NixOS's systemd module
  # reads these flags and leaves out the matching units.
  # meta.outputsToInstall is not part of the derivation, so the systemd and dbus store paths
  # stay the same. Only the man pages leave: system-path realizes every output a package
  # installs (even with documentation off), and no binary cache has these locally built ones,
  # so a guest rebuild would otherwise need them in the closure or recompile both.
  systemd = lib.addMetaAttrs { outputsToInstall = [ "out" ]; } ((prev.systemd.override {
    # systemdMinimal's feature set (pkgs/top-level/all-packages.nix), except what NixOS needs:
    # logind (the rebuild tool's DBus bindings require login1.Manager.xml) and PAM
    # (user-sessions.service).
    withAcl = false; withAnalyze = false; withApparmor = false; withAudit = false;
    withHwdb = false; # the matching NixOS hardware database is overridden below
    withQrencode = false; # both initrd references to bsod are suppressed above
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
    # The changes from nixos-real's systemd above (withVConsole = false) and here: a container
    # has no console to set up (console.enable = false) and no kernel modules to load
    # (configuration.nix suppresses the units that would run modprobe).
    withKmod = false;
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
  # systemdMinimal (and systemdLibs through it) is `systemd.override { ... }` of the systemd
  # above and does not set withKmod itself, so it would inherit withKmod = false and rebuild
  # util-linux, PAM, libcap and everything else linking libudev. Restore its stock value.
  systemdMinimal = prev.systemdMinimal.override { withKmod = true; };
  host = prev.emptyDirectory; # optional bind DNS client, not networking/DHCP
  # libbsd only supplies readpassphrase(), for which shadow has its own fallback; tcb is
  # an alternative per-user shadow file layout. Users here live in /etc/shadow, written by
  # userborn and checked through PAM. One derivation, so su (shadow.su) follows.
  shadow = prev.shadow.override { withLibbsd = false; withTcb = false; };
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
})
