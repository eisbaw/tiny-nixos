# BusyBox as PID 1 after the pinned NixOS prepare-root/activate scripts, over a projected store.
{ pkgs ? import (import ./pin.nix) { } }:
let
  top = (import ./experiment.nix { inherit pkgs; }).toplevel;
  kernel = import ./kernel.nix { inherit pkgs; };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";

  image = pkgs.runCommand "busybox-activation.img" {
    nativeBuildInputs = with pkgs; [ python3 glibc.bin cpio xz squashfsTools xorriso ];
    passthru = { inherit kernel top check; };
  } ''
    expected=$(cat ${./toplevel.txt})
    [[ "${top}" == "$expected" ]] || { echo "Init scripts expect $expected, evaluated ${top}" >&2; exit 1; }
    mkdir -p store cd early/{dev,proc,sys,new,bin}
    python3 ${./source/project.py} store ${top}

    cp ${kernel}/bzImage cd/linux
    cp ${busybox} early/bin/busybox
    for name in cat chmod insmod mkdir mount sleep switch_root; do ln -s busybox "early/bin/$name"; done
    install -m755 ${./source/nixos-init} early/init
    (cd early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --lzma2=dict=1MiB --check=crc32 >cd/initrd.xz
    mksquashfs store store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} cd/
    cp ${./isolinux.cfg} cd/isolinux.cfg
    xorriso -as mkisofs -o $out -partition_cyl_align off -no-pad -V BBINIT -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin -append_partition 2 0x83 store.sqfs cd
  '';

  # Boots under QEMU (TCG): activation outputs, PID 1, respawn and poweroff.
  check = pkgs.runCommand "busybox-activation-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} --memory 64 | tee $out
  '';
in
image
