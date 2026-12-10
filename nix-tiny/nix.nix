# Static musl Nix 2.34.9 for the image: no AWS S3 store, no libcpuid, curl and libarchive without
# optional protocols/formats, -Os, per-function/data sections and --gc-sections at the final link,
# then stripped with build-time store references removed. The static build embeds its sandbox shell.
{ pkgs }:
let
  s = pkgs.pkgsStatic;
  components = (s.nixVersions.nixComponents_2_34.overrideScope (final: prev: {
    # Only Nix's own copies change, so the build tools of the static package set are not rebuilt.
    curl = s.curl.override {
      brotliSupport = false; http2Support = false; http3Support = false; idnSupport = false; pslSupport = false;
      scpSupport = false; gssSupport = false; zstdSupport = false; websocketSupport = false; ldapSupport = false;
      rtmpSupport = false;
    };
    libarchive = s.libarchive.override { xarSupport = false; };
    nix-store = prev.nix-store.override { withAWS = false; };
    nix-util = (prev.nix-util.override { libcpuid = null; }).overrideAttrs (p: {
      mesonFlags = map (f: if f == "-Dcpuid=enabled" then "-Dcpuid=disabled" else f) (p.mesonFlags or [ ]);
    });
  })).overrideAllMesonComponents (finalAttrs: prevAttrs: {
    mesonBuildType = "minsize";
    preConfigure = (prevAttrs.preConfigure or "") + ''
      export NIX_CFLAGS_COMPILE="''${NIX_CFLAGS_COMPILE-} -ffunction-sections -fdata-sections"
    '';
  });
  # --gc-sections only at the final link: the libraries are pre-linked with `ld -r`, which rejects it.
  src = components.nix-cli.overrideAttrs (prevAttrs: {
    preConfigure = (prevAttrs.preConfigure or "") + ''
      export NIX_LDFLAGS="''${NIX_LDFLAGS-} --gc-sections"
    '';
  });
in
{
  cli = pkgs.runCommand "nix-tiny-${src.version}" {
    nativeBuildInputs = [ pkgs.binutils pkgs.nukeReferences ];
  } ''
    mkdir -p $out/bin
    strip --strip-all -o $out/bin/nix ${src}/bin/nix
    nuke-refs $out/bin/nix
    for l in ${src}/bin/*; do [ -L "$l" ] && ln -s nix "$out/bin/''${l##*/}"; done
  '';
}
