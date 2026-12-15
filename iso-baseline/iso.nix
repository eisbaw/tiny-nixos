# Smallest bootable NixOS ISO (~91 MiB). Boots to an autologin root shell.
# Continues https://natkr.com/2026-06-19-nixos-but-smol/ -- see README.md.
#
#   nix-build smallest-iso/iso.nix --attr isoImage --no-out-link
#
# iso-baseline: siraben's gist iso.nix (revision 86f99eba), changed only to build
# against this folder's pin.nix instead of `import ../.`, with the system passed
# explicitly so the flake can evaluate it purely, plus the pin-compat.nix module below.
# See README.md for every deviation.
{ nixpkgs ? import ./pin.nix, system ? builtins.currentSystem }:
let
  # systemd stripped to the core (pid1/journald/logind/udev/pam/nss/seccomp).
  # Applied as an OVERLAY below, not just `systemd.package`, so libsystemd
  # consumers (dbus, util-linux, ...) don't pull a second full ~63 MiB systemd.
  slimSystemdFlags = {
    withAnalyze = false;
    withApparmor = false;
    withAudit = false;
    withBootloader = false;
    withCoredump = false;
    withCryptsetup = false;
    withDocumentation = false;
    withEfi = false;
    withFido2 = false;
    withGcrypt = false;
    withHomed = false;
    withHostnamed = false;
    withHwdb = false;
    withImportd = false;
    withLibarchive = false; # only importd used it -> also drops openssl
    withLibBPF = false;
    withMachined = false;
    withNetworkd = false;
    withNspawn = false;
    withOomd = false;
    withOpenSSL = false; # safe: the features that assert on it are all off above
    withPCRE2 = false;
    withPolkit = false;
    withPortabled = false;
    withQrencode = false;
    withRemote = false;
    withRepart = false;
    # withResolved stays on: nss-resolve is tied to withNss and meson rejects the
    # combination otherwise.
    withSysupdate = false;
    withTimesyncd = false;
    withTpm2Tss = false;
    withUkify = false;
    withVConsole = false; # console.enable is off -> drops kbd
    withVmspawn = false;
  };
  pkgs = import nixpkgs {
    inherit system;
    overlays = [
      (final: prev: {
        systemd = prev.systemd.override slimSystemdFlags;

        # Minimal util-linux everywhere. The full build (+ its sqlite) is pulled
        # by agetty/mount/activation directly, so a $PATH swap can't remove it.
        # Replicated inline -- referencing util-linuxMinimal would form a cycle.
        util-linux = prev.util-linux.override {
          cryptsetupSupport = false;
          nlsSupport = false;
          ncursesSupport = false;
          shadowSupport = false;
          translateManpages = false;
          pamSupport = false; # PAM lastlog is disabled below -> drops sqlite
          withLastlog = false;
          # systemdSupport stays: provides the lib/tmpfiles.d NixOS collects.
        };

        # Reuse our slim systemd for dbus's systemctl (drops the separate ~21 MiB
        # systemd-minimal); x11Support off drops the libX11 stack from a headless
        # image.
        dbus = prev.dbus.override {
          systemdMinimal = final.systemd;
          x11Support = false;
        };
      })
    ];
  };
in
# iso-baseline: pin-compat.nix holds every change to the gist's configuration.
pkgs.nixos [ ./pin-compat.nix (
  { lib, config, ... }:
  {
    system.stateVersion = "26.05";
    services.getty.autologinUser = "root";
    # Serial console: makes the headless image usable and lets us watch boot.
    boot.kernelParams = [
      "console=tty0"
      "console=ttyS0,115200"
    ];

    imports = [
      "${pkgs.path}/nixos/modules/installer/cd-dvd/iso-image.nix"
      # Stub so the many modules that read programs.ssh don't pull it in.
      { options.programs.ssh = lib.mkOption { }; }
    ];
    image.baseName = lib.mkForce "nixos";

    # --- Compression ---
    isoImage.squashfsCompression = "xz -Xdict-size 100% -Xbcj x86";
    # xz the initrd too. NOTE: the kernel's built-in XZ initramfs decoder cannot
    # read multi-threaded (-T0) streams -- they truncate and panic at root mount.
    boot.initrd.compressor = "xz";
    boot.initrd.compressorArgs = [ "-9" "-e" "--check=crc32" ];

    # --- No Nix / docs / locale archive ---
    nix.enable = false;
    systemd.services.register-nix-paths = lib.mkForce { };
    documentation.enable = false;
    documentation.man.enable = false;
    # C.UTF-8 is built into glibc -> ship no locale archive, no login warnings.
    i18n.defaultLocale = "C.UTF-8";
    i18n.supportedLocales = lib.mkForce [ ];

    # --- No networking (not needed to reach a shell; sheds dhcpcd + iproute2) ---
    networking.firewall.enable = false;
    networking.useDHCP = false;
    networking.dhcpcd.enable = false;
    networking.resolvconf.enable = false;

    # --- Closure trims ---
    security.sudo.enable = false; # useless for autologin-root; leaks headers
    security.sudo-rs.enable = false;
    programs.nano.enable = lib.mkForce false; # nano -> libmagic's `file` (~11 MiB)
    services.lvm.enable = false; # no LVM volumes here
    console.enable = false; # no keymap/font setup -> drops kbd; VGA console is fine
    environment.etc."udev/hwdb.bin".source = lib.mkForce ( # ~13 MiB, useless in a VM
      builtins.toFile "empty-hwdb.bin" ""
    );
    # Keep security.wrappers: pam_unix needs unix_chkpwd or login loops with
    # "Authentication service cannot retrieve authentication info".

    # Match the stripped systemd: these default-on modules point at binaries we
    # removed, and login is the only thing enabling lastlog / su the only thing
    # forwarding X auth.
    systemd.coredump.enable = false;
    systemd.oomd.enable = false;
    services.timesyncd.enable = false;
    security.pam.services.login.lastlog.enable = lib.mkForce false; # -> drops sqlite
    security.pam.services.su.forwardXAuth = lib.mkForce false; # -> drops libX11

    disabledModules = [ "programs/ssh.nix" ];
    environment.defaultPackages = lib.mkForce [ ];
    # systemPackages = corePackages, but with coreutils-full swapped for the lean
    # coreutils (already in the closure) and $PATH-only tools removed. Anything
    # activation uses is referenced by store path and stays regardless -- this
    # only sheds packages that exist solely to be in $PATH.
    environment.systemPackages = lib.mkForce (
      map (p: if lib.getName p == "coreutils-full" then pkgs.coreutils else p) (
        builtins.filter (
          p:
          !builtins.elem (lib.getName p) [
            "bind" # the DNS `host` tool -> bind (~4 MiB)
            "iputils" # ping
            "curl"
            "hostname"
            "iproute2" # networking off; `ip` would only drag in elfutils
            "libressl" # corePackages' netcat is libressl's nc
            # Optional archive/diff tools nothing in the boot path needs:
            "gnutar"
            "bzip2"
            "cpio"
            "diffutils"
            "which"
            "time"
            "mkpasswd"
            "getconf"
          ]
        ) config.environment.corePackages
      )
    );
    system.extraDependencies = lib.mkForce [ ];

    # --- initrd: only the modules a QEMU/KVM guest needs to find the CD ---
    # Drop the default module zoo. iso-image already adds squashfs/iso9660/
    # overlay/uas and the etc-overlay adds erofs; append (no mkForce) so they stay.
    boot.initrd.includeDefaultModules = false;
    boot.initrd.availableKernelModules = [
      "ata_piix" # QEMU i440FX IDE cdrom
      "ahci" # QEMU q35 SATA cdrom
      "sr_mod" # SCSI/ATAPI CD-ROM
      "sd_mod" # SCSI disk (virtio-scsi / USB)
      "virtio_pci"
      "virtio_blk"
      "virtio_scsi"
    ];
    # systemd-bsod is a qrencode feature we stripped; drop the initrd's hardcoded
    # references to it.
    boot.initrd.systemd.suppressedUnits = [ "systemd-bsod.service" ];
    boot.initrd.systemd.suppressedStorePaths = [
      "${config.boot.initrd.systemd.package}/lib/systemd/systemd-bsod"
    ];

    # --- Kernel ---
    # XZ self-compression -> smaller bzImage than the default zstd.
    boot.kernelPatches = [
      {
        name = "xz-compress";
        patch = null;
        structuredExtraConfig = with lib.kernel; {
          KERNEL_ZSTD = lib.mkForce no;
          KERNEL_XZ = yes;
        };
      }
    ];
    # Strip the (now unused) on-disk kernel modules from the system toplevel.
    system.systemBuilderCommands = lib.mkAfter "rm $out/kernel-modules";

    # --- etc-overlay + userborn replace perl; switch-to-configuration is dead
    # weight on an immutable image (drops ~10 MiB C++ stdlib) ---
    system.etc.overlay.enable = true;
    system.etc.overlay.mutable = false;
    services.userborn.enable = true;
    system.switch.enable = false;
  }
) ]
