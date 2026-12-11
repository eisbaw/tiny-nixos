# Managed default for ordinary nix-shell imports. Channels remain source providers,
# not a way to silently switch the compiler/runtime back to GNU. Explicit imports
# of other nixpkgs trees are outside this default-workflow guarantee.
args:
import /nix/var/nix/profiles/per-user/root/channels/nixos
  ((builtins.removeAttrs args [ "system" "localSystem" "crossSystem" ]) // {
    localSystem = { config = "x86_64-unknown-linux-musl"; };
    crossSystem = null;
  })
