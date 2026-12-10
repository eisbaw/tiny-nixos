# Size-optimized BusyBox + static Nix image with a multi-user, sandboxed nix-daemon.
{ pkgs ? import (import ./pin.nix) { } }:
let
  kernel = import ./kernel.nix { inherit pkgs; };
  nix = import ./nix.nix { inherit pkgs; };
  closure = pkgs.closureInfo { rootPaths = [ nix.cli ]; };
  busybox = "${import ./busybox.nix { inherit pkgs; }}/bin/busybox";
  syslinux = pkgs.syslinux;
  init = pkgs.replaceVars ./source/initramfs-init { nix = nix.cli; };
  setup = pkgs.replaceVars ./source/nix-setup { nix = nix.cli; roots = "${nix.cli}"; };
  probe = pkgs.replaceVars ./source/nix-probe { nix = nix.cli; };

  image = pkgs.runCommand "nix-tiny.img" {
    nativeBuildInputs = with pkgs; [ python3 cpio xz squashfsTools dosfstools mtools util-linux ];
    passthru = { inherit kernel nix check; };
  } ''
    mkdir -p store boot early/{dev,proc,sys,new,bin,run}
    cp -a ${nix.cli} store/
    python3 ${./source/register.py} store ${closure}/registration early/run/nix-registration

    cp ${busybox} early/bin/busybox
    for name in cat chmod cp mkdir mount sleep switch_root; do ln -s busybox "early/bin/$name"; done
    install -m755 ${init} early/init
    install -m755 ${./source/console} early/console
    install -m644 ${setup} early/run/nix-setup
    install -m644 ${probe} early/run/nix-probe
    install -m644 ${./source/nix-demo.nix} early/run/nix-demo.nix
    (cd early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --lzma2=dict=1MiB --check=crc32 >boot/initrd.xz
    mksquashfs store store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress

    # Boot partition: FAT12 with SYSLINUX, sized to its contents (no ISO9660 cylinder padding).
    cp ${kernel}/bzImage boot/linux
    cp ${./syslinux.cfg} boot/syslinux.cfg
    payload=$(du -cb boot/* ${syslinux}/share/syslinux/ldlinux.c32 | tail -1 | cut -f1)
    mkfs.fat -C -F 12 -s 2 -S 512 -n NIXTINY -R 1 fat.img $(( (payload + 70000) / 1024 + 64 ))
    mcopy -i fat.img boot/* ::/
    ${syslinux}/bin/syslinux --install fat.img

    # MBR (SYSLINUX boot code) + partition 1 (FAT, bootable) + partition 2 (squashfs store), packed back to back.
    fat=$(( $(stat -c %s fat.img) / 512 )); sq=$(( $(stat -c %s store.sqfs) / 512 ))
    truncate -s $(( (1 + fat + sq) * 512 )) disk.img
    printf 'label: dos\nstart=1, size=%d, type=c, bootable\nstart=%d, size=%d, type=83\n' $fat $((1 + fat)) $sq \
      | sfdisk -q --no-reread disk.img
    dd if=${syslinux}/share/syslinux/mbr.bin of=disk.img bs=440 count=1 conv=notrunc status=none
    dd if=fat.img of=disk.img bs=512 seek=1 conv=notrunc status=none
    dd if=store.sqfs of=disk.img bs=512 seek=$((1 + fat)) conv=notrunc status=none
    mv disk.img $out
  '';

  # Boots twice under QEMU (TCG): the base BusyBox probe, then the nix-daemon probe.
  check = pkgs.runCommand "nix-tiny-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} --memory 128 --initramfs-only | tee $out
    python3 ${./check-nix.py} ${image} --memory 128 | tee -a $out
  '';
in
image
