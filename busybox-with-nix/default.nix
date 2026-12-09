# busybox-activation plus a registered Nix 2.28.3 CLI closure, writable through a tmpfs overlay.
{ pkgs ? import (import ./pin.nix) { } }:
let
  top = (import ./experiment.nix { inherit pkgs; }).toplevel;
  kernel = import ./kernel.nix { inherit pkgs; };
  nixInstaller = pkgs.callPackage ./source/fetch-nix.nix { };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";
  cli = "/nix/store/xlg2s2hdngc2gjb6kfwac1g7b4q2pcg5-nix-2.28.3";

  image = pkgs.runCommand "busybox-with-nix.img" {
    nativeBuildInputs = with pkgs; [ python3 glibc.bin cpio xz squashfsTools xorriso ];
    passthru = { inherit kernel top nixInstaller check; };
  } ''
    expected=$(cat ${./toplevel.txt})
    [[ "${top}" == "$expected" ]] || { echo "Init scripts expect $expected, evaluated ${top}" >&2; exit 1; }
    mkdir -p store cd early/{dev,proc,sys,new,bin}
    python3 ${./source/project.py} store ${top}

    tar xJf ${nixInstaller}
    inst=nix-2.28.3-x86_64-linux
    python3 ${./source/closure.py} $inst/.reginfo ${cli} closure early/registration
    diff <(sort closure) <(sort ${./source/closure}) || { echo "Nix closure differs from source/closure" >&2; exit 1; }
    while read -r path; do cp -a "$inst/store/''${path#/nix/store/}" store/; done <closure

    cp ${kernel}/bzImage cd/linux
    cp ${busybox} early/bin/busybox
    for name in cat chmod insmod mkdir mount sleep switch_root; do ln -s busybox "early/bin/$name"; done
    install -m755 ${./source/init} early/init
    install -m644 ${./source/demo.nix} early/demo.nix
    install -m644 ${./source/probe} early/probe
    (cd early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --lzma2=dict=1MiB --check=crc32 >cd/initrd.xz
    mksquashfs store store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} cd/
    cp ${./isolinux.cfg} cd/isolinux.cfg
    xorriso -as mkisofs -o $out -partition_cyl_align off -no-pad -V BBINIT -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin -append_partition 2 0x83 store.sqfs cd
  '';

  # Boots under QEMU (TCG) and builds, verifies and installs a derivation offline in the guest.
  check = pkgs.runCommand "busybox-with-nix-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} --memory 128 | tee $out
  '';
in
image
