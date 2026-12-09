let
  busybox = builtins.path { path = ./builder; name = "busybox-builder"; };
in derivation {
  name = "guest-hello";
  system = builtins.currentSystem;
  builder = "${busybox}/busybox";
  args = [ "sh" "-eu" "-c" ''
    ${busybox}/busybox mkdir -p "$out/bin"
    printf '#!/bin/sh\necho built-in-guest\n' > "$out/bin/hello"
    ${busybox}/busybox chmod 755 "$out/bin/hello"
  '' ];
}
