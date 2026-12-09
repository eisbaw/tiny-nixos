# NixOS with a slimmed systemd runtime: the sandboxed equivalent of ./build.
{ pkgs ? import (import ./pin.nix) { } }:
let
  top = (import ./experiment.nix { inherit pkgs; }).toplevel;
  kernel = import ./kernel.nix { inherit pkgs; };
  plugins = import ./plugins.nix { inherit pkgs; };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";

  image = pkgs.runCommand "nixos-systemd-slim.img" {
    nativeBuildInputs = with pkgs; [ python3 binutils cpio xz squashfsTools xorriso ];
    passthru = { inherit kernel plugins top check; };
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

    mkdir -p out/cd out/early/{dev,proc,sys,new,bin}
    cp ${kernel}/bzImage out/cd/linux
    cp ${busybox} out/early/bin/busybox
    for name in mount mkdir cat chmod switch_root sleep; do ln -s busybox "out/early/bin/$name"; done
    cp ${./early-init} out/early/init
    chmod 755 out/early/init
    (cd out/early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --check=crc32 >out/cd/initrd.xz
    mksquashfs out/store out/store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} out/cd/
    cp ${./isolinux.cfg} out/cd/isolinux.cfg
    xorriso -as mkisofs -o $out -partition_cyl_align off -no-pad -V NIXOS_TINY -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin -append_partition 2 0x83 out/store.sqfs out/cd
  '';

  # Boots the disk under QEMU (TCG) and runs the serial-console login probe.
  check = pkgs.runCommand "nixos-systemd-slim-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} | tee $out
  '';
in
image
