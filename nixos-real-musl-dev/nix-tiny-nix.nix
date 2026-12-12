# Copied from ../nix-tiny/nix.nix (each variant folder is self-contained).
# Static musl Nix 2.34.9 for the image, built for size:
# - every static C library Nix links is compiled with -Os -ffunction-sections -fdata-sections,
#   and the final link uses --gc-sections, so unused functions and data are dropped;
# - no AWS S3 store, no libcpuid; curl with TLS via mbedTLS but without optional protocols; libarchive without
#   XAR or OpenSSL; libgit2 without HTTPS/SSH (Nix fetches git remotes with the git CLI anyway);
# - nixpkgs hardening flags are off (size over exploit mitigations, see README);
# - Nix itself is built with meson buildtype=minsize, without brotli (.nar.br caches unsupported);
# - the binary is stripped and its build-time store references are removed.
# The sandbox shell is the system BusyBox (see source/nix-setup), not one embedded in Nix.
{ pkgs
  # "gcc" (pkgsStatic default, GCC 15), "gcc16" (pkgsStatic.gcc16Stdenv) or "clang"
  # (pkgsStatic.clangStdenv) for the Nix components.
, compiler ? "gcc"
  # Link-time optimization of the Nix components via meson b_lto (with clang: llvm-ar and lld).
, lto ? true
}:
let
  lib = pkgs.lib;
  sectionFlags = drv: drv.overrideAttrs (p: {
    # The native-musl static cross driver names its compiler but collect2 uses ld.
    # Supply the runnable native linker to all leaf builds, not just libc bootstrap.
    depsBuildBuild = (p.depsBuildBuild or [ ]) ++ [ pkgs.binutils ];
    hardeningDisable = [ "all" ];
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
  # mbedTLS as a TLS 1.2/1.3 client for curl only: no server side, DTLS, PSK/static-DH key exchanges,
  # legacy ciphers, rare curves, X.509/PEM writing, error strings or self tests.
  minimalMbedtls = mbedtls: mbedtls.overrideAttrs (p: {
    doCheck = false; # its TLS test suite needs the server side removed here
    nativeBuildInputs = (p.nativeBuildInputs or [ ]) ++ [ pkgs.buildPackages.python3 ];
    postPatch = (p.postPatch or "") + "\n" + lib.concatMapStrings (o: "python3 scripts/config.py unset MBEDTLS_${o}\n") [
      "SSL_SRV_C" "SSL_PROTO_DTLS" "SSL_DTLS_ANTI_REPLAY" "SSL_DTLS_HELLO_VERIFY" "SSL_DTLS_CLIENT_PORT_REUSE"
      "SSL_DTLS_CONNECTION_ID" "SSL_DTLS_CONNECTION_ID_COMPAT" "SSL_COOKIE_C" "SSL_TICKET_C" "SSL_RENEGOTIATION"
      "KEY_EXCHANGE_PSK_ENABLED" "KEY_EXCHANGE_DHE_PSK_ENABLED" "KEY_EXCHANGE_ECDHE_PSK_ENABLED" "KEY_EXCHANGE_RSA_PSK_ENABLED"
      "KEY_EXCHANGE_RSA_ENABLED" "KEY_EXCHANGE_DHE_RSA_ENABLED" "KEY_EXCHANGE_ECDH_ECDSA_ENABLED" "KEY_EXCHANGE_ECDH_RSA_ENABLED"
      "ECP_DP_SECP192R1_ENABLED" "ECP_DP_SECP224R1_ENABLED" "ECP_DP_SECP192K1_ENABLED" "ECP_DP_SECP224K1_ENABLED"
      "ECP_DP_SECP256K1_ENABLED" "ECP_DP_BP256R1_ENABLED" "ECP_DP_BP384R1_ENABLED" "ECP_DP_BP512R1_ENABLED" "ECP_DP_CURVE448_ENABLED"
      "CAMELLIA_C" "ARIA_C" "CCM_C" "CMAC_C" "DES_C" "DHM_C" "NIST_KW_C" "RIPEMD160_C" "SHA3_C" "LMS_C" "PKCS7_C"
      "PEM_WRITE_C" "PK_WRITE_C" "X509_CRT_WRITE_C" "X509_CSR_WRITE_C" "ERROR_C" "SELF_TEST" "VERSION_FEATURES"
    ];
  });
  # Leaf C libraries that never call back into Nix's C++ code need no unwind tables
  # (no exception can propagate through their frames).
  leafLibs = [ "zstd" "xz" "bzip2" "zlib" "libsodium" "libblake3" "pcre2" "lzo" "acl" "attr" "libseccomp" "mbedtls"
               "openssl" "lowdown" "llhttp" ];
  noUnwind = drv: drv.overrideAttrs (p: {
    preConfigure = (p.preConfigure or "") + "\n" + ''
      export NIX_CFLAGS_COMPILE="''${NIX_CFLAGS_COMPILE-} -fno-asynchronous-unwind-tables -fno-unwind-tables"
    '';
  });
  s = pkgs.pkgsStatic.appendOverlays [ (final: prev:
    if prev.stdenv.hostPlatform.isStatic
    then lib.genAttrs libs (n: (if lib.elem n leafLibs then noUnwind else lib.id) (sectionFlags (
      if n == "sqlite" then minimalSqlite prev.sqlite else if n == "mbedtls" then minimalMbedtls prev.mbedtls else prev.${n})))
      // {
        # All static dependencies (including Boost/GMP outside the diet list) need ld.
        stdenv = pkgs.stdenvAdapters.overrideMkDerivationArgs (args: {
          depsBuildBuild = (args.depsBuildBuild or [ ]) ++ [ pkgs.binutils ];
        }) prev.stdenv;
        # This recipe receives unoverlaid native tools, not the NixOS package set.
        # Its own static-musl bootstrap needs the native linker too (collect2 uses ld).
        musl = prev.musl.overrideAttrs (p: {
          depsBuildBuild = (p.depsBuildBuild or [ ]) ++ [
            (import pkgs.path { localSystem.config = "x86_64-unknown-linux-musl"; }).binutils
          ];
        });
      }
    else { }) ];
  clang = compiler == "clang";
  llvm = pkgs.buildPackages.llvmPackages;
  # The static musl GCC has its unwinder in libgcc.a and ships no libgcc_eh.a, but clang's
  # driver adds -lgcc_eh to static links. An empty archive satisfies it.
  gccEhStub = pkgs.runCommand "libgcc_eh-stub" { nativeBuildInputs = [ llvm.bintools-unwrapped ]; } ''
    mkdir -p $out/lib && llvm-ar rc $out/lib/libgcc_eh.a
  '';
  # source/nix-no-brotli.patch drops libutil's brotli sinks, so no brotli library is linked.
  components = ((s.nixVersions.nixComponents_2_34.appendPatches [ ./source/nix-no-brotli.patch ]).overrideScope (final: prev: {
  } // lib.optionalAttrs clang { stdenv = s.clangStdenv; }
    // lib.optionalAttrs (compiler == "gcc16") { stdenv = s.gcc16Stdenv; } // {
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
    } // lib.optionalAttrs (compiler == "gcc16") {
      # file-descriptor.cc uses SYS_close_range without <sys/syscall.h>; GCC <= 15's
      # libstdc++ pulled it in via bits/atomic_wait.h, GCC 16's no longer does.
      postPatch = (p.postPatch or "") + ''
        sed -i '1i #include <sys/syscall.h>' unix/file-descriptor.cc
      '';
    });
  })).overrideAllMesonComponents (finalAttrs: prevAttrs: {
    depsBuildBuild = (prevAttrs.depsBuildBuild or [ ]) ++ [ pkgs.binutils ];
    mesonBuildType = "minsize";
    hardeningDisable = [ "all" ];
    preConfigure = (prevAttrs.preConfigure or "") + ''
      export NIX_CFLAGS_COMPILE="''${NIX_CFLAGS_COMPILE-} -ffunction-sections -fdata-sections"
    '' + lib.optionalString clang ''
      export AR=llvm-ar RANLIB=llvm-ranlib
      export NIX_CFLAGS_LINK="''${NIX_CFLAGS_LINK-} -fuse-ld=lld -L${gccEhStub}/lib"
    '';
  } // lib.optionalAttrs clang {
    nativeBuildInputs = (prevAttrs.nativeBuildInputs or [ ]) ++ [ llvm.lld llvm.bintools-unwrapped ];
  } // lib.optionalAttrs lto {
    mesonFlags = (prevAttrs.mesonFlags or [ ]) ++ [ "-Db_lto=true" ];
  } // lib.optionalAttrs (lto && !clang) {
    # GCC ICEs in the incremental LTO link of meson's `g++ -r` prelink (modref_tree::merge,
    # GCC PR 101625, or add_symbol_to_partition_1), on 15.3 and 16.2 alike. Build plain
    # archives instead; the final link takes them --whole-archive (see src below), which
    # keeps the static-initializer registrations the prelink was there for.
    postPatch = (prevAttrs.postPatch or "") + ''
      sed -i 's/prelink : true/prelink : false/' meson.build
    '';
  });
  # --gc-sections only at the final link: `ld -r` (the pre-link without GCC LTO) rejects it.
  src = components.nix-cli.overrideAttrs (prevAttrs: {
    preConfigure = (prevAttrs.preConfigure or "") + ''
      export NIX_LDFLAGS="''${NIX_LDFLAGS-} --gc-sections"
    '' + lib.optionalString (lto && !clang) ''
      export NIX_LDFLAGS_BEFORE="''${NIX_LDFLAGS_BEFORE-} --whole-archive -lnixcmd -lnixmain -lnixflake -lnixexpr -lnixfetchers -lnixstore -lnixutil --no-whole-archive"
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
