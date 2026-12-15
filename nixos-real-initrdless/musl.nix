# Use musl for the entire target package set, not a glibc -> musl library substitution.
# The native build tools remain glibc-based; none belong in the guest closure.
# Full stripping is a separate experiment: mixing it in would hide what musl alone changes.
{ lib, pkgs, ... }:
{
  nixpkgs.buildPlatform = "x86_64-linux";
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
    # The setuid-wrapper module needs only glibc's unsecvars.h. srcOnly otherwise retains
    # the cross-glibc toolchain as build dependencies; use the same native sources instead.
    srcOnly = drv: if (drv.pname or "") == "glibc" then
      (import pkgs.path { system = "x86_64-linux"; }).srcOnly
        (import pkgs.path { system = "x86_64-linux"; }).glibc
      else prev.srcOnly drv;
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
    # to the build platform's compiler (it also uses glibc's internal __uint64_t names).
    # utils/Makefile misuses CC_FOR_BUILD for the installed isohybrid tools: use CC there.
    syslinux = prev.syslinux.overrideAttrs (p: {
      depsBuildBuild = (p.depsBuildBuild or [ ]) ++ [ final.buildPackages.stdenv.cc ];
      postPatch = p.postPatch + ''
        sed -i 's/\$(CC_FOR_BUILD)/$(CC)/g' utils/Makefile
        ! grep -qF '$(CC_FOR_BUILD)' utils/Makefile
      '';
      makeFlags = p.makeFlags ++ map (tool: "${lib.toUpper tool}=${final.stdenv.cc.targetPrefix}${tool}")
        [ "ld" "objdump" "objcopy" "strip" "ar" "nm" "ranlib" ]
        ++ [ "CC=${final.stdenv.cc.targetPrefix}gcc" ];
    });
    # systemd dlopen()s libmount, kmod and PAM from libsystemd-shared, whose RUNPATH lists
    # them. glibc searches the RUNPATH of the object that calls dlopen; musl searches only the
    # main program's (ldso/dynlink.c: dlopen -> load_library(file, head)), so systemd (first
    # seen in the former initrd) fails to mount /run ('Failed to mangle mount options ...: Not supported').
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
    # libcap's optional Go bindings build captree with the native Go toolchain, and the Go
    # binary keeps a reference to the build platform's tzdata: a second, native copy in the
    # guest. Nothing uses the Go bindings or captree; capsh, getcap and setcap stay.
    libcap = prev.libcap.override { withGo = false; };
    # Bash's loadable builtins (lib/bash, ~0.7 MB per build) are only reachable through
    # 'enable -f', which nothing in the system runs. Both target builds are in the closure:
    # the interactive bash and runtimeShell's bashNonInteractive. Only here: with glibc,
    # bashNonInteractive is the stdenv's shell, and overriding bash (which bashInteractive
    # aliases) changes the inputs of GHC, LLVM and rustc builds; overriding bashInteractive
    # alone would add a second bash, as pkgs.bash users (extlinux, udev rules) keep the first.
    bash = prev.bash.overrideAttrs (p: { postInstall = (p.postInstall or "") + "rm -r $out/lib/bash\n"; });
    bashNonInteractive = prev.bashNonInteractive.overrideAttrs (p: { postInstall = (p.postInstall or "") + "rm -r $out/lib/bash\n"; });
    # pcre2 (2.1 MB) serves only grep -P and less's search. Deliberate feature loss: grep -P
    # (--perl-regexp) is gone; grep's POSIX basic/extended (-G/-E) and fixed (-F) syntaxes stay,
    # and less searches with POSIX extended regexes. No script, unit or gate uses grep -P.
    # Only here: with glibc, gnugrep is the bootstrap stdenv's (it replaces an overlay's) and
    # every unit's PATH refers to it, so pcre2 stays in that closure.
    gnugrep = prev.gnugrep.overrideAttrs (p: {
      buildInputs = builtins.filter (x: lib.getName x != "pcre2") p.buildInputs;
      configureFlags = (p.configureFlags or [ ]) ++ [ "--disable-perl-regexp" ];
    });
    less = prev.less.overrideAttrs (p: assert lib.elem "--with-regex=pcre2" p.configureFlags; {
      buildInputs = builtins.filter (x: lib.getName x != "pcre2") p.buildInputs;
      configureFlags = map (f: if f == "--with-regex=pcre2" then "--with-regex=posix" else f) p.configureFlags;
    });
    # The terminfo compiler and converters (tic, captoinfo, infotocap, infocmp) move from
    # ncurses' runtime output to its dev output: nothing at runtime compiles or decompiles
    # terminfo (terminfo sources are compiled on the build machine), and dev is what a build
    # that lists ncurses as an input gets, so builds still find them; 'nix-shell -p
    # ncurses.dev' provides them interactively. clear, reset, tabs, tput, tset and the
    # terminfo database stay. Only here: with glibc, ncurses is an input of ~500 cached
    # derivations (full Python, LLVM via libedit, ...), all of which a change would rebuild.
    ncurses = prev.ncurses.overrideAttrs (p: {
      postFixup = (p.postFixup or "") + ''
        mkdir -p $dev/bin
        mv $out/bin/{tic,captoinfo,infotocap,infocmp} $dev/bin/
      '';
    });
    util-linux = prev.util-linux.overrideAttrs (p: {
      buildInputs = builtins.filter (x: lib.getName x != "sqlite") p.buildInputs;
    });
  }) ];
}
