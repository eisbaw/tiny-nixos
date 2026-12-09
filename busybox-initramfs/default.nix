# BusyBox as PID 1 straight from the initramfs: no NixOS activation, no store.
{ pkgs ? import (import ./pin.nix) { } }:
let
  kernel = import ./kernel.nix { inherit pkgs; };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";

  image = pkgs.runCommand "busybox-initramfs.img" {
    nativeBuildInputs = with pkgs; [ cpio xz xorriso ];
    passthru = { inherit kernel check; };
  } ''
    mkdir -p cd early/{dev,proc,sys,new,bin}
    cp ${kernel}/bzImage cd/linux
    cp ${busybox} early/bin/busybox
    for name in cat chmod insmod mkdir mount sleep switch_root; do ln -s busybox "early/bin/$name"; done
    install -m755 ${./source/initramfs-init} early/init
    install -m755 ${./source/console} early/console
    (cd early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --lzma2=dict=1MiB --check=crc32 >cd/initrd.xz
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} cd/
    cp ${./isolinux.cfg} cd/isolinux.cfg
    xorriso -as mkisofs -o $out -partition_cyl_align off -no-pad -V BBINIT -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin cd
  '';

  # Boots under QEMU (TCG): PID 1, root shell, respawn and poweroff.
  check = pkgs.runCommand "busybox-initramfs-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} --memory 32 --initramfs-only | tee $out
  '';
in
image
