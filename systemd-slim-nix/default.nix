# systemd-slim plus a multi-user, sandboxed nix-daemon over a writable store overlay.
{ pkgs ? import (import ./pin.nix) { } }:
let
  top = (import ./experiment.nix { inherit pkgs; }).toplevel;
  kernel = import ./kernel.nix { inherit pkgs; };
  plugins = import ./plugins.nix { inherit pkgs; };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";
  nix = import ./nix.nix { inherit pkgs; };
  roots = [ top nix.cli nix.sandboxShell ];
  closure = pkgs.closureInfo { rootPaths = roots; };
  init = pkgs.replaceVars ./early-init { nix = nix.cli; };
  setup = pkgs.replaceVars ./source/nix-setup { nix = nix.cli; roots = toString roots; };
  probe = pkgs.replaceVars ./source/nix-probe { nix = nix.cli; };

  image = pkgs.runCommand "nixos-systemd-slim-nix.img" {
    nativeBuildInputs = with pkgs; [ python3 glibc.bin binutils cpio xz squashfsTools xorriso ];
    passthru = { inherit kernel plugins top nix check; };
  } ''
    expected=$(cat ${./toplevel.txt})
    [[ "${top}" == "$expected" ]] || { echo "Manifest expects $expected, evaluated ${top}" >&2; exit 1; }
    mkdir work && cd work
    cp ${./store-manifest.json.gz} store-manifest.json.gz
    cp ${./vm-hwdb.bin} vm-hwdb.bin
    python3 ${./restore.py}
    python3 ${./optimize.py} out/store --strip
    python3 ${./install-plugins.py} out/store ${plugins} ${top}/sw/bin/getent
    python3 ${./applets.py} out/store ${busybox}
    python3 ${./source/project-nix.py} out/store ${nix.cli} ${nix.sandboxShell}
    python3 ${./source/register.py} out/store ${closure}/registration out/early-registration

    mkdir -p out/cd out/early/{dev,proc,sys,new,bin}
    cp ${kernel}/bzImage out/cd/linux
    cp ${busybox} out/early/bin/busybox
    for name in mount mkdir cat chmod switch_root sleep; do ln -s busybox "out/early/bin/$name"; done
    install -m755 ${init} out/early/init
    install -m644 out/early-registration out/early/nix-registration
    install -m644 ${setup} out/early/nix-setup
    install -m644 ${probe} out/early/nix-probe
    install -m644 ${./source/nix-demo.nix} out/early/nix-demo.nix
    (cd out/early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --check=crc32 >out/cd/initrd.xz
    mksquashfs out/store out/store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} out/cd/
    cp ${./isolinux.cfg} out/cd/isolinux.cfg
    xorriso -as mkisofs -o $out -partition_cyl_align off -no-pad -V NIXOS_TINY -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin -append_partition 2 0x83 out/store.sqfs out/cd
  '';

  # Boots twice under QEMU (TCG): the base login probe, then the nix-daemon probe.
  check = pkgs.runCommand "nixos-systemd-slim-nix-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} --memory 256 | tee $out
    python3 ${./check-nix.py} ${image} --memory 256 --prompt "root@nixos:~]#" | tee -a $out
  '';
in
image
