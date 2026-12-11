# nix-tiny's static, stripped, LTO Nix (nix-tiny-nix.nix), packaged the way NixOS's nix
# modules expect nix.package: render the stock Nix source templates against the static
# binary. Building another full native Nix just to copy these three files is unnecessary.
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
    sed -e "s|@bindir@|$out/bin|g" -e 's|@storedir@|/nix/store|g' \
      -e 's|@localstatedir@|/nix/var|g' ${stock.src}/misc/systemd/$(basename "$f").in > $out/lib/$f
  done
  # No unrendered template variable or reference to a second Nix may remain.
  ! grep -rE '@[a-zA-Z_]+@' $out/lib
  ! grep -rhoE '/nix/store/[a-z0-9]{32}-nix-[^/]*' $out/lib | grep -vxF $out
''
