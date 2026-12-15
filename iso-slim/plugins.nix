{ pkgs ? import ./pkgs {} }:
let base = pkgs.systemd; in base.overrideAttrs (old: {
  outputs = [ "out" "dev" "man" ];
  buildPhase = ''
    runHook preBuild
    mkdir -p "$out" "$dev" "$man"
    for pair in pam_systemd:pam_systemd libnss_myhostname:nss-myhostname libnss_systemd:nss-systemd libnss_mymachines:nss-mymachines; do
      libname=''${pair%:*}
      srcname=''${pair#*:}
      obj=$(ninja -t targets all | cut -d: -f1 | grep -E "^$libname\\.so(\\.2)?\\.p/.*$srcname\\.c\\.o$" | head -1 || true)
      if [ -z "$obj" ]; then ninja -t targets all | grep "$srcname" | head -30; exit 1; fi
      mapfile -t objects < <(ninja -t targets all | cut -d: -f1 | grep -F "''${obj%%.p/*}.p/" | grep -E "[.]c[.]o$")
      ninja "''${objects[@]}"
      name=''${obj%%.p/*}
      sym=$(find ../src -name "$srcname.sym" -print -quit)
      flags=()
      case "$name" in libnss*) flags+=(-Wl,-z,nodelete);; esac
      $CC "''${flags[@]}" -shared -Wl,--as-needed,-z,relro,-z,now,-z,defs -Wl,--version-script="$sym" -Wl,-soname,"$name" \
        "''${objects[@]}" -L${base}/lib/systemd -L${base}/lib \
        -Wl,-rpath,${base}/lib/systemd:${base}/lib -lsystemd-shared-260 -lsystemd \
        -L${pkgs.pam}/lib -lpam_misc -lpam -o "$out/$name"
    done
  '';
  installPhase = "true";
  postFixup = "";
  doInstallCheck = false;
})
