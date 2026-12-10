# busybox-initramfs plus a Nix store partition and a multi-user, sandboxed nix-daemon.
{ pkgs ? import (import ./pin.nix) { } }:
let
  kernel = import ./kernel.nix { inherit pkgs; };
  nix = import ./nix.nix { inherit pkgs; };
  closure = pkgs.closureInfo { rootPaths = [ nix.cli nix.sandboxShell ]; };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";
  init = pkgs.replaceVars ./source/initramfs-init { nix = nix.cli; };
  setup = pkgs.replaceVars ./source/nix-setup { nix = nix.cli; roots = "${nix.cli} ${nix.sandboxShell}"; };
  probe = pkgs.replaceVars ./source/nix-probe { nix = nix.cli; };

  image = pkgs.runCommand "busybox-initramfs-nix.img" {
    nativeBuildInputs = with pkgs; [ python3 glibc.bin cpio xz squashfsTools xorriso ];
    passthru = { inherit kernel nix check; };
  } ''
    mkdir -p store cd early/{dev,proc,sys,new,bin,run}
    python3 ${./source/project-nix.py} store ${nix.cli} ${nix.sandboxShell}
    python3 ${./source/register.py} store ${closure}/registration early/run/nix-registration

    cp ${kernel}/bzImage cd/linux
    cp ${busybox} early/bin/busybox
    for name in cat chmod cp insmod mkdir mount sleep switch_root; do ln -s busybox "early/bin/$name"; done
    install -m755 ${init} early/init
    install -m755 ${./source/console} early/console
    install -m644 ${setup} early/run/nix-setup
    install -m644 ${probe} early/run/nix-probe
    install -m644 ${./source/nix-demo.nix} early/run/nix-demo.nix
    (cd early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --lzma2=dict=1MiB --check=crc32 >cd/initrd.xz
    mksquashfs store store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} cd/
    cp ${./isolinux.cfg} cd/isolinux.cfg
    xorriso -as mkisofs -o $out -partition_cyl_align off -no-pad -V BBINIT -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin -append_partition 2 0x83 store.sqfs cd
  '';

  # Boots twice under QEMU (TCG): the base BusyBox probe, then the nix-daemon probe.
  check = pkgs.runCommand "busybox-initramfs-nix-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} --memory 128 --initramfs-only | tee $out
    python3 ${./check-nix.py} ${image} --memory 128 | tee -a $out
  '';
in
image
