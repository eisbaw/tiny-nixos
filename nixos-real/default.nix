# A minimal real NixOS: an unmodified NixOS system installed by nixpkgs' make-disk-image on a
# persistent ext4 root, with boot-menu generations, nix-daemon and nixos-rebuild.
# ext4BlockSize: the root filesystem's block size in bytes. make-disk-image hardcodes 4096
# for both mkfs.ext4 -b and its automatic sizing; smaller blocks waste less on the store's
# many small files and directories. Its sizing also budgets two blocks per inode, which is
# where most of the image's free space comes from: keep that budget at 8 KiB per inode, or
# a 1 KiB image has no room left for even a sandboxed build (falsified with the stock rule).
{ pkgs ? import (import ./pin.nix) { }, musl ? false, ext4BlockSize ? 4096 }:
let
  lib = pkgs.lib;
  system = extra: if musl then import "${pkgs.path}/nixos/lib/eval-config.nix" {
    modules = [ ./configuration.nix ./musl.nix extra ];
  } else pkgs.nixos { imports = [ ./configuration.nix extra ]; };
  gen1 = system { };
  # What the check switches to: the same configuration plus one package.
  gen2 = system ({ pkgs, ... }: { environment.systemPackages = [ pkgs.hello ]; });

  makeDiskImage = let
    src = builtins.readFile "${pkgs.path}/nixos/lib/make-disk-image.nix";
    stock = "blockSize = toString (4 * 1024);";
    inodeBudget = "diskUsage=$(( (diskUsage + 2 * numInodes) * \${blockSize} ))";
    patched = builtins.replaceStrings [ stock inodeBudget ] [
      "blockSize = toString ${toString ext4BlockSize};"
      "diskUsage=$(( (diskUsage + ${toString (2 * 4096 / ext4BlockSize)} * numInodes) * \${blockSize} ))"
    ] src;
  in
    assert lib.elem ext4BlockSize [ 1024 2048 4096 ];
    # Fail loudly if a nixpkgs update moves either knob.
    assert lib.hasInfix stock src && lib.hasInfix inodeBudget src;
    if ext4BlockSize == 4096 then import "${pkgs.path}/nixos/lib/make-disk-image.nix"
    else import (builtins.toFile "make-disk-image.nix" patched);

  disk = makeDiskImage {
    inherit pkgs lib;
    inherit (gen1) config;
    name = "nixos-real";
    format = "raw";
    partitionTableType = "legacy";
    diskSize = "auto";
    additionalSpace = "0M";
    copyChannel = false;
  };

  # Generation 2 as a file:// binary cache on its own ext4 disk, for the check to install from.
  cache = pkgs.runCommand "nixos-real-gen2-cache.img" { nativeBuildInputs = [ pkgs.e2fsprogs ]; } ''
    cp -r ${pkgs.mkBinaryCache { rootPaths = [ gen2.config.system.build.toplevel ]; }} root
    chmod -R u+w root && cp ${./nix-demo.nix} root/nix-demo.nix
    cp ${pkgs.replaceVars ./source/shell-probe.nix { hello = gen2.pkgs.hello; }} root/shell-probe.nix
    mkfs.ext4 -q -L gen2 -d root $out $(( $(du -sm root | cut -f1) * 11 / 10 + 32 ))M
  '';

  check = pkgs.runCommand "nixos-real-check" { nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ]; } ''
    cp ${disk}/nixos.img disk.img && chmod u+w disk.img
    python3 ${./check.py} disk.img ${cache} \
      --gen1 ${gen1.config.system.build.toplevel} --gen2 ${gen2.config.system.build.toplevel} | tee $out
  '';
  # The image file itself, like the other variants (make-disk-image outputs a directory).
  image = pkgs.runCommand "nixos-real.img" { } "ln -s ${disk}/nixos.img $out";
in
image // { inherit disk gen1 gen2 cache check; }
