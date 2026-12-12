# Channels provide source, but cannot silently replace the managed native-musl default.
# Explicit imports of other package sets are outside this default-workflow guarantee.
args:
import ./native.nix (args // {
  source = /nix/var/nix/profiles/per-user/root/channels/nixos;
})
