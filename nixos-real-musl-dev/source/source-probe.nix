# Intentionally absent from the validation cache: the guest must execute its native compiler.
with import <nixpkgs> { };
runCommandCC "musl-dev-guest-source-probe" { } ''
  mkdir -p $out/bin
  cat > probe.c <<'EOF'
  #include <stdio.h>
  int main(void) { puts("musl-dev-source"); return 0; }
  EOF
  "$CC" probe.c -o $out/bin/probe
  test "$($out/bin/probe)" = musl-dev-source
''
