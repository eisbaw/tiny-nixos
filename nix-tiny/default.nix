# Size-optimized BusyBox + static Nix image with a multi-user, sandboxed nix-daemon.
{ pkgs ? import (import ./pin.nix) { }, compiler ? "gcc", lto ? true }:
let
  kernel = import ./kernel.nix { inherit pkgs; };
  nix = import ./nix.nix { inherit pkgs compiler lto; };
  # Only the CA bundle file from cacert, for curl's TLS (nix.conf ssl-cert-file).
  caBundle = pkgs.runCommand "ca-bundle" { } "install -Dm444 ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt $out/ca-bundle.crt";
  closure = pkgs.closureInfo { rootPaths = [ nix.cli caBundle ]; };
  busybox = "${import ./busybox.nix { inherit pkgs; }}/bin/busybox";
  init = pkgs.replaceVars ./source/initramfs-init { nix = nix.cli; };
  setup = pkgs.replaceVars ./source/nix-setup { nix = nix.cli; roots = "${nix.cli} ${caBundle}"; caBundle = "${caBundle}/ca-bundle.crt"; };
  probe = pkgs.replaceVars ./source/nix-probe { nix = nix.cli; };

  image = pkgs.runCommand "nix-tiny.img" {
    nativeBuildInputs = with pkgs; [ python3 cpio xz squashfsTools nasm util-linux ];
    passthru = { inherit kernel nix caBundle check; };
  } ''
    mkdir -p store boot early/{dev,proc,sys,new,bin,run}
    cp -a ${nix.cli} ${caBundle} store/
    python3 ${./source/register.py} store ${closure}/registration early/run/nix-registration

    cp ${busybox} early/bin/busybox
    for name in cat chmod cp mkdir mount sleep switch_root; do ln -s busybox "early/bin/$name"; done
    install -m755 ${init} early/init
    install -m755 ${./source/console} early/console
    install -m644 ${setup} early/run/nix-setup
    install -m644 ${probe} early/run/nix-probe
    install -m644 ${./source/nix-demo.nix} early/run/nix-demo.nix
    install -m755 ${./source/udhcpc.script} early/run/udhcpc.script
    (cd early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --lzma2=dict=1MiB --check=crc32 >boot/initrd.xz
    mksquashfs store store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress

    # Boot: a 440-byte MBR loader (source/mbr.asm) reads the kernel and initrd from raw sectors
    # right after the MBR. Partition 1 (type 0xda, non-FS data) covers them; partition 2 is the store.
    cp ${kernel}/bzImage boot/linux
    sec() { echo $(( ($(stat -c %s "$1") + 511) / 512 )); }
    ks=$(sec boot/linux); is=$(sec boot/initrd.xz); sq=$(( $(stat -c %s store.sqfs) / 512 ))
    printf 'db "%s", 0\n' "$(cat ${./cmdline})" > cmdline.inc
    nasm -f bin -I./ -DKERNEL_LBA=1 -DKERNEL_SECTORS=$ks -DINITRD_LBA=$((1 + ks)) -DINITRD_SECTORS=$is \
      -DINITRD_SIZE=$(stat -c %s boot/initrd.xz) -o mbr.bin ${./source/mbr.asm}
    truncate -s $(( (1 + ks + is + sq) * 512 )) disk.img
    printf 'label: dos\nstart=1, size=%d, type=da, bootable\nstart=%d, size=%d, type=83\n' $((ks + is)) $((1 + ks + is)) $sq \
      | sfdisk -q --no-reread disk.img
    dd if=mbr.bin of=disk.img bs=440 count=1 conv=notrunc status=none
    dd if=boot/linux of=disk.img bs=512 seek=1 conv=notrunc status=none
    dd if=boot/initrd.xz of=disk.img bs=512 seek=$((1 + ks)) conv=notrunc status=none
    dd if=store.sqfs of=disk.img bs=512 seek=$((1 + ks + is)) conv=notrunc status=none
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
