# Offline nix-shell smoke test: the dependency is from the generation-2 cache, not PATH.
derivation {
  name = "nix-shell-probe";
  system = builtins.currentSystem;
  builder = "/bin/sh";
  hello = "@hello@";
  shellMarker = "from-nix-shell";
}
