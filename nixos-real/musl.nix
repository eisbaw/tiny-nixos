# Use musl for the entire target package set, not a glibc -> musl library substitution.
# The native build tools remain glibc-based; none belong in the guest closure.
{ lib, pkgs, ... }:
{
  nixpkgs.buildPlatform = "x86_64-linux";
  nixpkgs.hostPlatform = "x86_64-unknown-linux-musl";
  services.nscd.enable = false; # musl does not implement glibc's NSS/nscd protocol.
  system.nssModules = lib.mkForce [ ];
  nixpkgs.overlays = [ (final: prev: lib.optionalAttrs prev.stdenv.hostPlatform.isMusl {
    # The setuid-wrapper module needs only glibc's unsecvars.h. srcOnly otherwise retains
    # the cross-glibc toolchain as build dependencies; use the same native sources instead.
    srcOnly = drv: if (drv.pname or "") == "glibc" then
      (import pkgs.path { system = "x86_64-linux"; }).srcOnly
        (import pkgs.path { system = "x86_64-linux"; }).glibc
      else prev.srcOnly drv;
    # Strip as part of the derivation, before NAR hashes are registered. Editing installed
    # store paths afterwards would break nix-store --verify and binary-cache integrity.
    stdenv = prev.stdenvAdapters.addAttrsToDerivation {
      stripDebugFlags = [ "--strip-unneeded" "-p" ];
      stripAllList = [ "bin" "sbin" ];
    } prev.stdenv;
  }) ];
}
