{
  description = "Boot-tested tiny NixOS x86-64 BIOS disk and ISO images";

  # Same tarball as each folder's pin.nix, so flake and per-folder builds evaluate identically.
  inputs.nixpkgs = {
    url = "https://releases.nixos.org/nixos/26.05/nixos-26.05.15577.02c2b5b48355/nixexprs.tar.xz";
    flake = false;
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      lib = pkgs.lib;
      variants = [
        "systemd" "systemd-slim" "busybox-activation" "busybox-initramfs" "busybox-with-nix"
        "systemd-nix" "systemd-slim-nix" "busybox-activation-nix" "busybox-initramfs-nix" "nix-tiny"
        "nixos-real" "nixos-real-initrdless" "nixos-real-musl-dev" "iso-baseline"
      ];
      images = lib.genAttrs variants (name: import ./${name} { inherit pkgs; });
      # Hybrid ISOs keep their .iso extension in result/; everything else is a raw disk .img.
      isoVariants = [ "iso-baseline" ];
      extension = name: if lib.elem name isoVariants then "iso" else "img";
    in
    {
      packages.${system} = images // {
        default = pkgs.linkFarm "tiny-nixos-images"
          (map (name: { name = "${name}.${extension name}"; path = images.${name}; }) variants);
      };

      # Each check boots its image under QEMU (TCG) inside the build sandbox.
      checks.${system} = lib.mapAttrs (_: image: image.check) images;

      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [ just qemu python3 ];
      };
    };
}
