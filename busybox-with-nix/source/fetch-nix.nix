# Official Nix 2.28.3 binary installer; its store paths are the guest Nix CLI closure.
{ fetchurl }:
fetchurl {
  url = "https://releases.nixos.org/nix/nix-2.28.3/nix-2.28.3-x86_64-linux.tar.xz";
  sha256 = "08pab4mph6h3v80fgcsdb22dw219k76n2gvdg5kn3mfm0ryq9lc5";
}
