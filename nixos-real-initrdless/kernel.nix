# Linux 6.18.66 from kernel.config: systemd-slim's built-in-everything config plus ext4,
# virtio-net and module support (for modules.builtin; there are no loadable modules).
{ pkgs }:
pkgs.linuxManualConfig {
  inherit (pkgs.linuxPackages.kernel) version src;
  configfile = ./kernel.config;
  allowImportFromDerivation = false;
  config = builtins.listToAttrs (map
    (l: let m = builtins.match "(CONFIG_[A-Za-z0-9_]+)=(.*)" l; in { name = builtins.elemAt m 0; value = builtins.elemAt m 1; })
    (builtins.filter (l: builtins.match "CONFIG_[A-Za-z0-9_]+=.*" l != null) (pkgs.lib.splitString "\n" (builtins.readFile ./kernel.config))));
}
