# siraben's smallest bootable NixOS ISO (iso.nix), built on this folder's pin: the in-repo
# baseline every later ISO variant is measured against.
{ pkgs ? import (import ./pin.nix) { } }:
let
  nixos = import ./iso.nix { nixpkgs = pkgs.path; inherit (pkgs.stdenv.hostPlatform) system; };
  inherit (nixos) config;

  # Boots the ISO from -cdrom under QEMU (TCG) and runs the serial-console probe.
  check = pkgs.runCommand "iso-baseline-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${iso} \
      --kernel ${config.boot.kernelPackages.kernel.modDirVersion} \
      --toplevel ${config.system.build.toplevel} | tee $out
  '';

  # The ISO file itself, like the other variants' image files (make-iso9660-image outputs a
  # directory with iso/nixos.iso and nix-support/).
  iso = pkgs.runCommand "iso-baseline.iso" {
    passthru = { inherit nixos config check; inherit (config.system.build) isoImage toplevel; };
  } "ln -s ${config.system.build.isoImage}/iso/${config.image.fileName} $out";
in
iso
