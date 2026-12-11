# Native musl NixOS and development defaults, installed on persistent uncompressed ext4.
# pkgs supplies host-only image/QEMU tooling; every guest package uses native musl.
{ pkgs ? import (import ./pin.nix) { } }:
let
  lib = pkgs.lib;
  native = import pkgs.path { localSystem = { config = "x86_64-unknown-linux-musl"; }; };
  system = extra: import "${pkgs.path}/nixos/lib/eval-config.nix" {
    system = null; # platforms come from musl.nix, including in pure flake evaluation
    modules = [ ./configuration.nix ./musl.nix ./development.nix extra ];
  };
  gen1 = system { };
  # What the check switches to: the same configuration plus one package.
  gen2 = system ({ pkgs, ... }: { environment.systemPackages = [ pkgs.hello ]; });

  disk = import "${pkgs.path}/nixos/lib/make-disk-image.nix" {
    inherit pkgs lib;
    inherit (gen1) config;
    name = "nixos-real-musl-dev";
    format = "raw";
    partitionTableType = "legacy";
    diskSize = "auto";
    additionalSpace = "0M";
    copyChannel = false;
  };

  # Generation 2 as a file:// binary cache on its own ext4 disk, for the check to install from.
  # Disposable offline validation fixture, not production storage: source channel and
  # native SDK mirror what online provisioning must download/build without GNU tools.
  cache = pkgs.runCommand "nixos-real-musl-dev-gen2-cache.img" {
    nativeBuildInputs = [ pkgs.e2fsprogs pkgs.gnutar pkgs.xz ];
  } ''
    cp -r ${pkgs.mkBinaryCache { rootPaths = [ gen2.config.system.build.toplevel
      native.stdenv native.bashInteractive native.hello native.binutils ]; }} root
    chmod -R u+w root && cp ${./nix-demo.nix} root/nix-demo.nix
    cp ${./audit.py} root/audit.py
    cp ${./source/source-probe.nix} root/source-probe.nix
    printf '%s\n' ${native.stdenv} ${native.bashInteractive} ${native.hello} ${native.binutils} > root/sdk-paths
    tar -C ${pkgs.path} -cJf root/nixexprs.tar.xz .
    mkfs.ext4 -q -L gen2 -d root $out $(( $(du -sm root | cut -f1) * 11 / 10 + 32 ))M
  '';

  auditCheck = import ./audit-check.nix { inherit pkgs; };
  check = pkgs.runCommand "nixos-real-musl-dev-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 pkgs.binutils ];
  } ''
    test -d ${auditCheck}
    python3 ${./audit.py} --closure ${gen1.config.system.build.toplevel}
    cp ${disk}/nixos.img disk.img && chmod u+w disk.img
    python3 ${./check.py} disk.img ${cache} \
      --gen1 ${gen1.config.system.build.toplevel} --gen2 ${gen2.config.system.build.toplevel} \
      --python ${gen1.pkgs.python3Minimal}/bin/python3 --readelf ${native.binutils}/bin/readelf | tee $out
  '';
  # The image file itself, like the other variants (make-disk-image outputs a directory).
  image = pkgs.runCommand "nixos-real-musl-dev.img" { } "ln -s ${disk}/nixos.img $out";
in
image // { inherit disk gen1 gen2 cache check native auditCheck; }
