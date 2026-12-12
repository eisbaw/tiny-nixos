# Native musl for applications AND build tools; x86-64 uses nixpkgs minimal-bootstrap.
# No GNU build platform or libc substitution is used. Full stripping is separate.
{ lib, pkgs, ... }:
{
  nixpkgs.buildPlatform = "x86_64-unknown-linux-musl";
  nixpkgs.hostPlatform = "x86_64-unknown-linux-musl";
  services.nscd.enable = false; # musl does not implement glibc's NSS/nscd protocol.
  system.nssModules = lib.mkForce [ ];
  # A legacy, unused environment variable of the system builder (top-level.nix) that makes
  # Perl with two modules a build input of every system generation. The perlless profile
  # keeps Perl out of the closure, so nothing at runtime can use it. With glibc it comes
  # from the binary cache; with musl a local nixos-rebuild would cross-compile Perl.
  system.systemBuilderArgs.perl = lib.mkForce "";
  # After configuration.nix's overlay, so these see (not replace) its package overrides.
  nixpkgs.overlays = lib.mkAfter [ (final: prev: lib.optionalAttrs prev.stdenv.hostPlatform.isMusl {
    # The required glibc unsecvars.h remains source data, extracted by the native musl
    # srcOnly builder. Do not import a GNU package set for this build-only header.
    # Target-only build edges that the glibc set gets from the binary cache but musl would
    # build from source. Neither reaches an installed output: full Python only patches the
    # shebang of routel in iproute2's uninstalled "scripts" output, and SQLite only backs
    # liblastlog2, which configuration.nix disables (withLastlog = false). Scoped to the
    # musl set, so native build tools (GHC, LLVM, rustc) keep their cached derivations.
    iproute2 = prev.iproute2.overrideAttrs (p: {
      buildInputs = builtins.filter (x: lib.getName x != "python3") p.buildInputs;
    });
    # syslinux's Makefiles hardcode unprefixed tool names (mk/syslinux.mk: CC = gcc, LD = ld,
    # ...), which a cross stdenv does not provide. Name the target toolchain for all of it:
    # the Linux installers (extlinux) must link musl, and the -m32 -ffreestanding firmware
    # is built by an x86-64 gcc without 32-bit libraries, as in the native build. The EFI
    # ELF-to-PE converter runs during the build, so it keeps CC_FOR_BUILD, which stdenv sets
    # to the musl build platform's compiler; its private integer types are patched below.
    # utils/Makefile misuses CC_FOR_BUILD for the installed isohybrid tools: use CC there.
    syslinux = prev.syslinux.overrideAttrs (p: {
      depsBuildBuild = (p.depsBuildBuild or [ ]) ++ [ final.buildPackages.stdenv.cc ];
      postPatch = p.postPatch + ''
        sed -i 's/\$(CC_FOR_BUILD)/$(CC)/g' utils/Makefile
        ! grep -qF '$(CC_FOR_BUILD)' utils/Makefile
        # The EFI converter also runs on musl now: use public, fixed-width C types.
        sed -i '/^#define EFI_WRAPPER_H$/a #include <stdint.h>' efi/wrapper.h
        substituteInPlace efi/wrapper.c efi/wrapper.h \
          --replace-fail __uint8_t uint8_t --replace-fail __uint16_t uint16_t \
          --replace-fail __uint32_t uint32_t --replace-fail __uint64_t uint64_t
        ! grep -E '__uint(8|16|32|64)_t' efi/wrapper.c efi/wrapper.h
      '';
      makeFlags = p.makeFlags ++ map (tool: "${lib.toUpper tool}=${final.stdenv.cc.targetPrefix}${tool}")
        [ "ld" "objdump" "objcopy" "strip" "ar" "nm" "ranlib" ]
        ++ [ "CC=${final.stdenv.cc.targetPrefix}gcc" ];
    });
    # systemd dlopen()s libmount, kmod and PAM from libsystemd-shared, whose RUNPATH lists
    # them. glibc searches the RUNPATH of the object that calls dlopen; musl searches only the
    # main program's (ldso/dynlink.c: dlopen -> load_library(file, head)), so the initrd's
    # systemd fails to mount /run ('Failed to mangle mount options ...: Not supported').
    # Give every program linked against the shared library that library's RUNPATH too.
    # systemdMinimal and systemdLibs are .override's of this package and inherit this
    # function; they have no libsystemd-shared, so leave their derivations unchanged.
    systemd = lib.addMetaAttrs prev.systemd.meta (prev.systemd.overrideAttrs (p: lib.optionalAttrs (p.pname == "systemd") {
      # autoPatchelfHook adds the dlopen() libraries to libsystemd-shared's RUNPATH in a
      # postFixup hook, which runs after the postFixup attribute: queue this after it.
      preFixup = (p.preFixup or "") + ''
        addSharedRunpathToPrograms() {
          shared=$(echo $out/lib/systemd/libsystemd-shared-*.so)
          rpath=$(patchelf --print-rpath "$shared")
          # Fail here, not at boot, if the dlopen()ed mount library is not on that path.
          found=
          for dir in ''${rpath//:/ }; do [ ! -e "$dir/libmount.so.1" ] || found=$dir; done
          if [ -z "$found" ]; then echo "libmount.so.1 is not on $shared's RUNPATH: $rpath" >&2; exit 1; fi
          count=0
          while IFS= read -r -d "" f; do
            if isELF "$f" && patchelf --print-needed "$f" | grep '^libsystemd-shared-' >/dev/null; then
              patchelf --add-rpath "$rpath" "$f"; count=$((count + 1))
            fi
          done < <(find $out -type f -not -name '*.so*' -print0)
          echo "added libsystemd-shared RUNPATH to $count programs"
          [ "$count" -gt 50 ] || { echo "expected more than 50 programs linking $shared" >&2; exit 1; }
        }
        postFixupHooks+=(addSharedRunpathToPrograms)
      '';
    }));
    # A unit test passes struct sockaddr_un * where POSIX takes struct sockaddr *. glibc's
    # transparent-union prototypes accept that; musl's (and GCC 15's default -Werror for
    # incompatible pointers) do not. Add the casts portable C needs; the test still runs.
    dbus-broker = prev.dbus-broker.overrideAttrs (p: {
      postPatch = (p.postPatch or "") + ''
        substituteInPlace src/util/test-sockopt.c \
          --replace-fail 'bind(fd, &address,' 'bind(fd, (struct sockaddr *)&address,' \
          --replace-fail 'connect(fd, address,' 'connect(fd, (struct sockaddr *)address,' \
          --replace-fail 'getsockname(fd_server, &address,' 'getsockname(fd_server, (struct sockaddr *)&address,'
      '';
    });
    # The static-musl bootstrap uses stdenvNoLibc; GCC's collect2 still searches for
    # unprefixed ld. Supply a native-musl linker (same x86-64 ELF target), not GNU libc
    # tooling. Only the static set changes; the normal native SDK stays cached.
    stdenv = if prev.stdenv.hostPlatform.isStatic then
      prev.stdenvAdapters.overrideMkDerivationArgs (args: {
        depsBuildBuild = (args.depsBuildBuild or [ ]) ++ [
          (import prev.path { localSystem.config = "x86_64-unknown-linux-musl"; }).binutils
        ];
      }) prev.stdenv else prev.stdenv;
    musl = prev.musl.overrideAttrs (p: lib.optionalAttrs prev.stdenv.hostPlatform.isStatic {
      # Import the unoverlaid native set: final.buildPackages.binutils recursively
      # depends on this static libc while the cross bootstrap stages are being wired.
      depsBuildBuild = (p.depsBuildBuild or [ ]) ++ [
        (import prev.path { localSystem.config = "x86_64-unknown-linux-musl"; }).binutils
      ];
    });
    # libcap's optional Go bindings build captree with the native Go toolchain, and the Go
    # binary keeps a reference to the build platform's tzdata: a second, native copy in the
    # guest. Nothing uses the Go bindings or captree; capsh, getcap and setcap stay.
    libcap = prev.libcap.override { withGo = false; };
    # The control-character test must exercise musl's built-in UTF-8 locale without
    # relying on the glibc locale(1) utility. Keep the security assertions enabled.
    rsync = prev.rsync.overrideAttrs (p: {
      patches = (p.patches or [ ]) ++ [ ./source/rsync-musl-locales.patch ];
    });
    util-linux = prev.util-linux.overrideAttrs (p: {
      buildInputs = builtins.filter (x: lib.getName x != "sqlite") p.buildInputs;
    });
  }) ];
}
