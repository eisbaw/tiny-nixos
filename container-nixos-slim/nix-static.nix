# nix-tiny's static, stripped, LTO Nix (nix-tiny-nix.nix), packaged the way NixOS's nix
# modules expect nix.package: the daemon's systemd units and tmpfiles rules come from the
# stock Nix, pointed at the static binary.
{ pkgs }:
let
  tiny = (import ./nix-tiny-nix.nix { inherit pkgs; }).cli;
  stock = pkgs.nix;
in
pkgs.runCommand "nix-${stock.version}" {
  passthru = { pname = "nix"; inherit (stock) version; };
} ''
  mkdir -p $out/lib/systemd/system $out/lib/tmpfiles.d
  cp -a ${tiny}/bin $out/bin
  for f in systemd/system/nix-daemon.service systemd/system/nix-daemon.socket tmpfiles.d/nix-daemon.conf; do
    sed -E "s|/nix/store/[a-z0-9]{32}-nix-[^/]*/|$out/|g" ${stock}/lib/$f > $out/lib/$f
  done
  # No reference to the stock Nix may remain.
  ! grep -rhoE '/nix/store/[a-z0-9]{32}-nix-[^/]*' $out/lib | grep -vxF $out
''
