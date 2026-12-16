# A NixOS 26.05 system for an OCI container: boot.isContainer (no kernel, modules, initrd,
# bootloader, udev or console), perlless, the slim package overrides of ../nixos-real and
# an immutable configuration (no switching, no rebuild tool, users generated at build time).
# default.nix pre-activates its /etc into the image; the container runs a shell, not systemd.
{ config, options, lib, pkgs, modulesPath, ... }:
let
  crossTarget = options.nixpkgs.hostPlatform.isDefined
    && config.nixpkgs.hostPlatform.config != config.nixpkgs.buildPlatform.config;
  forTarget = prev: attrs:
    if crossTarget && prev.stdenv.hostPlatform.config != config.nixpkgs.hostPlatform.config then { } else attrs;
  # Native tools, without this module's overlays (also works when the target is musl).
  tools = import pkgs.path { localSystem = pkgs.stdenv.buildPlatform; };
in
{
  # The two module re-imports below are copied from ../nixos-real/configuration.nix; see the
  # comments there for the referrer census behind each trimmed utility.
  disabledModules = [ "config/system-path.nix" "security/wrappers/default.nix" ];
  imports = [
    (modulesPath + "/profiles/minimal.nix")
    (modulesPath + "/profiles/perlless.nix")
    # Stock wrapper module; only the kernel headers that pkgsStatic propagates are filtered.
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
    # Stock system-path, with interactive-only default utilities replaced by empty paths
    # and without the /lib and /sbin links.
    (args@{ config, pkgs, ... }: let stock = import (modulesPath + "/config/system-path.nix") (args // {
      pkgs = pkgs // lib.genAttrs [ "curl" "netcat" "gnutar" "bzip2" "cpio" "diffutils"
        "which" "time" "mkpasswd" "getconf" "gawk" "procps" "iputils"
        "libcap" "gnupatch" "zstd" "xz" "gzip" "attr" ] (_: pkgs.emptyDirectory);
    });
    unlinked = [ "/lib" "/sbin" ];
    in
      assert lib.all (d: lib.elem d stock.config.environment.pathsToLink) unlinked;
      stock // { config = stock.config // {
        environment = stock.config.environment // {
          pathsToLink = lib.subtractLists unlinked stock.config.environment.pathsToLink;
        };
      }; })
  ];

  # The container runtime supplies the kernel, /dev, networking and resolv.conf
  # (container-config.nix: no kernel, modprobe config, udev, console or bootloader).
  boot.isContainer = true;
  system.stateVersion = "26.05";
  i18n.defaultLocale = "C.UTF-8";
  i18n.supportedLocales = lib.mkForce [ ];

  # Immutable image: a new configuration is a new image, not a switch inside the container.
  # That drops switch-to-configuration and nixos-rebuild (with its Python), and lets userborn
  # write passwd/group/shadow at build time into the etc closure (its "appliance" mode).
  system.switch.enable = false;
  services.userborn.static = true;
  system.tools.nixos-rebuild.enable = false;
  system.tools.nixos-generate-config.enable = false;
  system.tools.nixos-option.enable = false;
  system.tools.nixos-install.enable = false;
  system.tools.nixos-enter.enable = false;
  system.tools.nixos-build-vms.enable = false;

  # The runtime's network namespace is already configured; no DHCP client or firewall.
  networking.useDHCP = false;
  networking.dhcpcd.enable = false;
  networking.firewall.enable = false;
  networking.hostName = "nixos";

  security.sudo.enable = false;
  programs.nano.enable = false;
  programs.bash.completion.enable = false;
  programs.fuse.enable = false;
  programs.ssh.package = pkgs.runCommand "no-ssh-client" { } "mkdir $out";
  boot.bcache.enable = false;
  boot.kexec.enable = false;
  fonts.fontconfig.enable = false;
  systemd.coredump.enable = false;
  systemd.oomd.enable = false;
  # The runtime tears the container down; systemd never pivots back into a shutdown ramfs.
  systemd.shutdownRamfs.enable = false;
  # No kernel modules (overlay.nix builds systemd withKmod = false): drop the stock units
  # that would load them, including modprobe@, whose NixOS drop-in references kmod.
  systemd.suppressedSystemUnits = [ "modprobe@.service" "kmod-static-nodes.service" "systemd-modules-load.service" ];
  systemd.services."modprobe@".enable = false;
  # As in nixos-real: the manager and generators reuse the full util-linux instead of
  # util-linux-minimal, a second 11 MiB copy (fsPackages is empty: no fileSystems here).
  systemd.managerEnvironment.PATH = lib.mkForce (lib.makeBinPath (config.system.fsPackages ++ [ pkgs.util-linux ]));
  systemd.generatorPath = lib.mkForce (config.system.fsPackages ++ [ pkgs.util-linux ]);
  services.timesyncd.enable = false;
  services.nscd.enable = false;
  system.nssModules = lib.mkForce [ ];
  security.pam.services.login.lastlog.enable = lib.mkForce false;
  security.pam.services.su.forwardXAuth = lib.mkForce false;
  environment.etc."ssl/trust-source".enable = false;
  # Kernel sysctls belong to the host. This file is derived from the (unused) NixOS kernel's
  # config, which the musl build would otherwise have to configure from source.
  environment.etc."sysctl.d/55-nixos-aslr-entropy.conf".enable = false;
  # Container runtimes bind-mount their own /etc/hosts, /etc/hostname and /etc/resolv.conf.
  # Through a store symlink that mount lands on the store path (nix-store --verify then
  # reports it modified), so ship these as regular files (resolv.conf is not generated here).
  environment.etc.hosts.mode = "0644";
  environment.etc.hostname.mode = "0644";
  users.allowNoPasswordLogin = true;

  nixpkgs.overlays = [ (import ./overlay.nix { inherit lib forTarget; }) ];

  # nix-tiny's static LTO Nix, as in nixos-real. container-config.nix points Nix at the
  # host's daemon (NIX_REMOTE=daemon, as for nixos-container); this image has no daemon
  # running, so Nix opens the image's own store directly.
  nix.package = import ./nix-static.nix { pkgs = tools; };
  nix.settings.sandbox-paths = [ "/bin/sh=${pkgs.busybox-sandbox-shell}/bin/busybox" ];
  environment.variables.NIX_REMOTE = lib.mkForce "local";
}
