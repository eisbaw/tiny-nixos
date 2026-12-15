# Linux 6.18.66 bzImage from kernel.defconfig (savedefconfig format), everything built in (no modules).
# extraConfig (Kconfig lines) is appended before olddefconfig. Empty keeps the derivation identical to
# nix-tiny's kernel; every `CONFIG_X=y` line in it must survive olddefconfig or the build fails.
{ pkgs ? import (import ./pin.nix) { }, extraConfig ? "" }:
let
  extra = pkgs.writeText "kernel-extra.config" extraConfig;
  wanted = builtins.filter (l: builtins.match "CONFIG_[A-Z0-9_]+=y" l != null) (pkgs.lib.splitString "\n" extraConfig);
in
pkgs.stdenv.mkDerivation {
  pname = "linux-tiny";
  inherit (pkgs.linuxPackages.kernel) version src;
  nativeBuildInputs = with pkgs; [ bison flex bc perl elfutils openssl python3 xz ];
  hardeningDisable = [ "all" ];
  makeFlags = [ "ARCH=x86_64" ];
  postPatch = "patchShebangs scripts";
  configurePhase = ''
    runHook preConfigure
    cp ${./kernel.defconfig} .config
'' + pkgs.lib.optionalString (extraConfig != "") ''
    chmod u+w .config && cat ${extra} >>.config
'' + ''
    make ARCH=x86_64 olddefconfig
'' + pkgs.lib.concatMapStrings (l: ''
    grep -qx '${l}' .config || { echo "olddefconfig dropped ${l}" >&2; exit 1; }
'') wanted + ''
    runHook postConfigure
  '';
  buildFlags = [ "bzImage" ];
  enableParallelBuilding = true;
  installPhase = ''
    install -Dm444 arch/x86/boot/bzImage $out/bzImage
    install -Dm444 .config $out/config
  '';
}
