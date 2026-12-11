# Audit controls live on the build host only; no GNU fixture enters the VM store.
{ pkgs }:
let
  native = import pkgs.path { localSystem = { config = "x86_64-unknown-linux-musl"; }; };
  controls = pkgs.runCommandCC "musl-dev-audit-gnu-controls" {
    buildInputs = [ pkgs.glibc.static ];
  } ''
    mkdir -p $out
    echo '#include <stdio.h>
    int main(void) { puts("audit control"); return 0; }' > main.c
    $CC main.c -o $out/dynamic
    $CC -static main.c -L${pkgs.glibc.static}/lib -o $out/static
    printf '#!%s/bin/bash\nexit 0\n' ${pkgs.bash} > $out/script
  '';
  positive = native.runCommandCC "musl-dev-audit-positive" { } ''
    mkdir -p $out
    echo 'int main(void) { return 0; }' > main.c
    $CC main.c -o $out/dynamic
    $CC -static main.c -o $out/static
    $out/dynamic && $out/static
  '';
in pkgs.runCommand "musl-dev-audit-check" {
  nativeBuildInputs = [ pkgs.python3 pkgs.binutils ];
} ''
  mkdir -p $out
  python3 ${./audit.py} --paths ${positive} > $out/positive.json
  for kind in dynamic static script; do
    if python3 ${./audit.py} --paths ${controls}/$kind > $out/$kind.json; then
      echo "GNU $kind control incorrectly passed the audit" >&2; exit 1
    fi
  done
  grep -q 'GNU interpreter' $out/dynamic.json
  grep -q 'static glibc runtime signature' $out/static.json
  grep -q 'GLIBC symbol version' $out/script.json
''
