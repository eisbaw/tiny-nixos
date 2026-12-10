# Linux 6.18.66 bzImage from kernel.defconfig (savedefconfig format), everything built in (no modules).
{ pkgs ? import (import ./pin.nix) { } }:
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
    make ARCH=x86_64 olddefconfig
    runHook postConfigure
  '';
  buildFlags = [ "bzImage" ];
  enableParallelBuilding = true;
  installPhase = ''
    install -Dm444 arch/x86/boot/bzImage $out/bzImage
    install -Dm444 .config $out/config
  '';
}
