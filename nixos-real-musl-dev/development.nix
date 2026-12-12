# Protect the system-wide package-set default while keeping ordinary channels usable.
{ config, lib, pkgs, ... }:
let
  packageSet = pkgs.runCommand "nixpkgs-musl-default" { } ''
    mkdir -p $out
    cp ${./package-set.nix} $out/default.nix
    cp ${./native.nix} $out/native.nix
    cp ${./package-overlays.nix} $out/package-overlays.nix
    mkdir $out/source
    cp ${./source/rsync-musl-locales.patch} $out/source/
    for dir in nixos lib pkgs; do
      ln -s /nix/var/nix/profiles/per-user/root/channels/nixos/$dir $out/$dir
    done
  '';
  managed = "nixpkgs=/etc/nixpkgs-musl";
in {
  system.defaultChannel = "https://releases.nixos.org/nixos/26.05/nixos-26.05.15577.02c2b5b48355";
  nix.nixPath = lib.mkForce [ managed "nixos-config=/etc/nixos/configuration.nix"
    "/nix/var/nix/profiles/per-user/root/channels" ];
  # Nix clients without a login environment use nix.conf, not sessionVariables.
  nix.settings.nix-path = lib.concatStringsSep ":" config.nix.nixPath;
  # The stock channel module prepends user channels; put the protected default ahead
  # of them afterwards. Preserve the tail for named channels and other lookups.
  environment.extraInit = lib.mkAfter ''
    export NIX_PATH="${managed}''${NIX_PATH:+:$NIX_PATH}"
  '';
  environment.etc."nixpkgs-musl".source = packageSet;
  environment.etc."nixos/development.nix" = { source = ./development.nix; mode = "0644"; };
  environment.etc."nixos/package-set.nix" = { source = ./package-set.nix; mode = "0644"; };
}
