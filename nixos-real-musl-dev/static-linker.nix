# Native GCC exposes the same prefixed aliases as the static target compiler.
# Resolve the target wrapper absolutely and give collect2 the raw linker search
# path; this preserves its target flags/libc and avoids native-helper ld wrappers.
{ pkgs, stdenv }:
let
  native = import pkgs.path { localSystem.config = "x86_64-unknown-linux-musl"; };
  selectTarget = ''
    export CC="$NIX_CC/bin/''${CC##*/}"
    export CXX="$NIX_CC/bin/''${CXX##*/}"
    export COMPILER_PATH="${native.binutils.bintools}/bin''${COMPILER_PATH:+:$COMPILER_PATH}"
  '';
in pkgs.stdenvAdapters.overrideMkDerivationArgs (args: {
  depsBuildBuild = (args.depsBuildBuild or [ ]) ++ [ native.binutils.bintools ];
  preConfigure = (args.preConfigure or "") + "\n" + selectTarget;
  preBuild = (args.preBuild or "") + "\n" + selectTarget;
}) stdenv
