# Built by an unprivileged user through nix-daemon. Fails unless the build is sandboxed:
# outside the sandbox /root and the cache disk mounted on /mnt would be visible.
derivation {
  name = "daemon-sandbox-probe";
  system = builtins.currentSystem;
  builder = "/bin/sh";
  args = [ "-c" "if [ -e /root ] || [ -e /mnt/nix-cache-info ]; then exit 1; fi; echo sandboxed > $out" ];
}
