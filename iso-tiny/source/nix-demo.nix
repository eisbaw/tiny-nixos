# Built by an unprivileged user through nix-daemon. Fails unless the build is sandboxed:
# outside the sandbox /root and this file would be visible.
derivation {
  name = "daemon-sandbox-probe";
  system = builtins.currentSystem;
  builder = "/bin/sh";
  args = [ "-c" "if [ -e /root ] || [ -e /run/nix-demo.nix ]; then exit 1; fi; echo sandboxed > $out" ];
}
