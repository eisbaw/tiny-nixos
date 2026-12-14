# A minimal real NixOS: an unmodified NixOS system installed by nixpkgs' make-disk-image on a
# persistent ext4 root, with boot-menu generations, nix-daemon and nixos-rebuild.
{ pkgs ? import (import ./pin.nix) { }, musl ? false }:
let
  lib = pkgs.lib;
  system = extra: if musl then import "${pkgs.path}/nixos/lib/eval-config.nix" {
    modules = [ ./configuration.nix ./musl.nix extra ];
  } else pkgs.nixos { imports = [ ./configuration.nix extra ]; };
  gen1 = system { };
  # What the check switches to: the same configuration plus one package.
  gen2 = system ({ pkgs, ... }: { environment.systemPackages = [ pkgs.hello ]; });

  disk = import "${pkgs.path}/nixos/lib/make-disk-image.nix" {
    inherit pkgs lib;
    inherit (gen1) config;
    name = "nixos-real";
    format = "raw";
    partitionTableType = "legacy";
    diskSize = "auto";
    additionalSpace = "0M";
    copyChannel = false;
  };

  # Generation 2 as a file:// binary cache on its own ext4 disk, for the check to install from.
  cache = pkgs.runCommand "nixos-real-gen2-cache.img" { nativeBuildInputs = [ pkgs.e2fsprogs ]; } ''
    cp -r ${pkgs.mkBinaryCache { rootPaths = [ gen2.config.system.build.toplevel ]; }} root
    chmod -R u+w root && cp ${./nix-demo.nix} root/nix-demo.nix
    cp ${pkgs.replaceVars ./source/shell-probe.nix { hello = gen2.pkgs.hello; }} root/shell-probe.nix
    mkfs.ext4 -q -L gen2 -d root $out $(( $(du -sm root | cut -f1) * 11 / 10 + 32 ))M
  '';

  check = pkgs.runCommand "nixos-real-check" { nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ]; } ''
    cp ${disk}/nixos.img disk.img && chmod u+w disk.img
    python3 ${./check.py} disk.img ${cache} \
      --gen1 ${gen1.config.system.build.toplevel} --gen2 ${gen2.config.system.build.toplevel} | tee $out
  '';
  # The image file itself, like the other variants (make-disk-image outputs a directory).
  image = pkgs.runCommand "nixos-real.img" { } "ln -s ${disk}/nixos.img $out";
in
image // { inherit disk gen1 gen2 cache check; }
