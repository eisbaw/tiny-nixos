# Linux 6.18.66 from kernel.config: systemd-slim's built-in-everything config plus ext4,
# virtio-net and module support (for modules.builtin; there are no loadable modules).
{ pkgs }:
(pkgs.linuxManualConfig {
  inherit (pkgs.linuxPackages.kernel) version src;
  configfile = ./kernel.config;
  allowImportFromDerivation = false;
  config = builtins.listToAttrs (map
    (l: let m = builtins.match "(CONFIG_[A-Za-z0-9_]+)=(.*)" l; in { name = builtins.elemAt m 0; value = builtins.elemAt m 1; })
    (builtins.filter (l: builtins.match "CONFIG_[A-Za-z0-9_]+=.*" l != null) (pkgs.lib.splitString "\n" (builtins.readFile ./kernel.config))));
}).overrideAttrs (p: {
  # System.map (2.2 MB) is symbol metadata for debuggers and out-of-tree module builds;
  # nothing in NixOS reads it (the boot loader takes only bzImage). Move it next to the
  # unstripped vmlinux in the dev output, which the system closure does not reference.
  postInstall = (p.postInstall or "") + ''
    mv $out/System.map $dev/System.map
  '';
})
