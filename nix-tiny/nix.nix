# Static musl Nix 2.34.9 for the image, built for size:
# - every static C library Nix links is compiled with -Os -ffunction-sections -fdata-sections,
#   and the final link uses --gc-sections, so unused functions and data are dropped;
# - no AWS S3 store, no libcpuid; curl with TLS via mbedTLS but without optional protocols; libarchive without
#   XAR or OpenSSL; libgit2 without HTTPS/SSH (Nix fetches git remotes with the git CLI anyway);
# - Nix itself is built with meson buildtype=minsize, without brotli (.nar.br caches unsupported);
# - the binary is stripped and its build-time store references are removed.
# The sandbox shell is the system BusyBox (see source/nix-setup), not one embedded in Nix.
{ pkgs }:
let
  lib = pkgs.lib;
  sectionFlags = drv: drv.overrideAttrs (p: {
    # Leading newline: some packages' preConfigure does not end with one.
    preConfigure = (p.preConfigure or "") + "\n" + ''
      export NIX_CFLAGS_COMPILE="''${NIX_CFLAGS_COMPILE-} -Os -ffunction-sections -fdata-sections"
    '';
  });
  libs = [ "openssl" "curl" "sqlite" "zstd" "brotli" "libgit2" "libarchive" "xz" "bzip2" "zlib" "libsodium" "libseccomp"
           "lowdown" "editline" "boehmgc" "pcre2" "llhttp" "libssh2" "libblake3" "lzo" "acl" "attr" "mbedtls" ];
  # Only host (static) packages change; the build-platform tools of the cross set stay cached.
  # SQLite with only what Nix's store database uses: none of the nixpkgs extras (FTS, RTREE, JSON, ...).
  minimalSqlite = sqlite: sqlite.overrideAttrs (p: {
    env = (p.env or { }) // {
      NIX_CFLAGS_COMPILE = toString [
        # Only OMITs the sqlite3 CLI (built alongside the library) still compiles with.
        "-DSQLITE_OMIT_LOAD_EXTENSION" "-DSQLITE_OMIT_SHARED_CACHE" "-DSQLITE_OMIT_JSON"
        "-DSQLITE_OMIT_TCL_VARIABLE" "-DSQLITE_DEFAULT_MEMSTATUS=0"
        "-DSQLITE_MAX_VARIABLE_NUMBER=250000" "-DSQLITE_MAX_EXPR_DEPTH=10000"
      ];
    };
    configureFlags = (p.configureFlags or [ ]) ++ [ "--disable-math" "--disable-json" "--disable-load-extension" ];
  });
  s = pkgs.pkgsStatic.appendOverlays [ (final: prev:
    if prev.stdenv.hostPlatform.isStatic
    then lib.genAttrs libs (n: sectionFlags (if n == "sqlite" then minimalSqlite prev.sqlite else prev.${n}))
    else { }) ];
  # source/nix-no-brotli.patch drops libutil's brotli sinks, so no brotli library is linked.
  components = ((s.nixVersions.nixComponents_2_34.appendPatches [ ./source/nix-no-brotli.patch ]).overrideScope (final: prev: {
    curl = (s.curl.override {
      brotliSupport = false; http2Support = false; http3Support = false; idnSupport = false; pslSupport = false;
      scpSupport = false; gssSupport = false; zstdSupport = false; websocketSupport = false; ldapSupport = false;
      rtmpSupport = false; opensslSupport = false;
    }).overrideAttrs (p: {
      # TLS via mbedTLS (much smaller than OpenSSL's libssl + providers). Only http(s)/file: transfers;
      # Nix does not use the other protocols or the MIME/form API.
      buildInputs = (p.buildInputs or [ ]) ++ [ s.mbedtls ];
      configureFlags = builtins.filter (f: f != "--without-ssl") (p.configureFlags or [ ]) ++ [ "--with-mbedtls=${s.mbedtls}" ]
        ++ map (f: "--disable-${f}") [
        "ftp" "ldap" "ldaps" "rtsp" "dict" "telnet" "tftp" "pop3" "imap" "smb" "smtp" "gopher" "mqtt" "ipfs"
        "manual" "ntlm" "aws" "doh" "alt-svc" "hsts" "mime" "form-api" "bindlocal" "kerberos-auth" "negotiate-auth"
      ];
    });
    # No other OpenSSL users than Nix's own MD5/SHA calls: libcrypto shrinks to those digests.
    libarchive = (s.libarchive.override { xarSupport = false; }).overrideAttrs (p: {
      configureFlags = (p.configureFlags or [ ]) ++ [ "--without-openssl" ];
    });
    libgit2 = s.libgit2.overrideAttrs (p: {
      cmakeFlags = (p.cmakeFlags or [ ]) ++ [ "-DUSE_HTTPS=OFF" "-DUSE_SSH=OFF" "-DUSE_SHA1=CollisionDetection" "-DUSE_SHA256=Builtin" ];
    });
    # No embedded sandbox shell: nix.conf maps /bin/sh in the sandbox to the system's static BusyBox.
    nix-store = prev.nix-store.override { withAWS = false; embeddedSandboxShell = false; withSandboxShell = false; };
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
