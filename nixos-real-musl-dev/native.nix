# One native-musl constructor for default guest imports and host build tools.
{ source, overlays ? [ ], ... }@args:
import source ((builtins.removeAttrs args [ "source" "system" "localSystem" "crossSystem" ]) // {
  localSystem = { config = "x86_64-unknown-linux-musl"; };
  crossSystem = null;
  overlays = [ (import ./package-overlays.nix) ] ++ overlays;
})
