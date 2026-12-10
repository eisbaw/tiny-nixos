# Pinned Nix 2.34.9 CLI and daemon, built without the AWS S3 store and with Boost built without ICU.
{ pkgs }:
let
  nixPkgs = import pkgs.path {
    inherit (pkgs) system;
    overlays = [ (final: prev: { boost = prev.boost.override { enableIcu = false; }; }) ];
  };
  components = nixPkgs.nixVersions.nixComponents_2_34.overrideScope (final: prev: {
    nix-store = prev.nix-store.override { withAWS = false; };
  });
in
{
  cli = components.nix-cli;
  sandboxShell = nixPkgs.busybox-sandbox-shell;
}
