# Linux 6.18.66 bzImage from kernel.config, everything built in (no modules).
# extraConfig lines are appended before olddefconfig. Each one must survive olddefconfig
# verbatim, because a dropped line (an unmet dependency) silently builds a kernel that cannot
# mount the CD.
{ pkgs ? import (import ./pin.nix) { }, extraConfig ? [ ] }:
pkgs.stdenv.mkDerivation {
  pname = "linux-tiny";
  inherit (pkgs.linuxPackages.kernel) version src;
  nativeBuildInputs = with pkgs; [ bison flex bc perl elfutils openssl python3 xz ];
  hardeningDisable = [ "all" ];
  makeFlags = [ "ARCH=x86_64" ];
  postPatch = "patchShebangs scripts";
  configurePhase = ''
    runHook preConfigure
    install -m644 ${./kernel.config} .config
    printf '%s\n' ${pkgs.lib.escapeShellArgs extraConfig} >>.config
    make ARCH=x86_64 olddefconfig
    for line in ${pkgs.lib.escapeShellArgs extraConfig}; do
      grep -qxF "$line" .config || { echo "olddefconfig dropped $line" >&2; exit 1; }
    done
    runHook postConfigure
  '';
  buildFlags = [ "bzImage" ];
  enableParallelBuilding = true;
  installPhase = ''
    install -Dm444 arch/x86/boot/bzImage $out/bzImage
    install -Dm444 .config $out/config
  '';
}
