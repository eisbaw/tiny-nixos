# nix-tiny's kernel, BusyBox and static LTO musl Nix as a hybrid El Torito ISO (CD-ROM and disk).
{ pkgs ? import (import ./pin.nix) { }, compiler ? "gcc", lto ? true
  # "initrd": the store rides in the xz initramfs that ISOLINUX loads, so after the boot loader nothing
  #   reads the CD and the kernel is nix-tiny's unchanged. "squashfs": nix-tiny's initrd + squashfs
  #   split, with store.sqfs as a file on the ISO9660 volume (needs CD-ROM, ISO9660 and loop drivers).
, layout ? "initrd"
  # xorriso options priced in the README; the defaults are the smallest that still boot.
, joliet ? false   # -J: a second (UCS-2) directory tree for Windows readers
, pad ? false      # mkisofs tail padding of 150 blocks (300 KiB) unless -no-pad
, cylAlign ? false # isohybrid: pad the image to a whole MBR cylinder unless -partition_cyl_align off
}:
assert builtins.elem layout [ "initrd" "squashfs" ];
let
  lib = pkgs.lib;
  squashfs = layout == "squashfs";
  kernel = import ./kernel.nix {
    inherit pkgs;
    # QEMU's -cdrom is an IDE drive on the PIIX3 controller of the `pc` machine. ATA selects SCSI;
    # the extras ATA and SCSI default to are off (QEMU needs no SATA port multipliers, ACPI _GTF
    # taskfiles, libata.force or the /proc/scsi interface).
    extraConfig = lib.optionalString squashfs ''
      CONFIG_ATA=y
      CONFIG_ATA_PIIX=y
      CONFIG_BLK_DEV_SR=y
      CONFIG_ISO9660_FS=y
      CONFIG_BLK_DEV_LOOP=y
      CONFIG_BLK_DEV_LOOP_MIN_COUNT=1
      # CONFIG_ATA_VERBOSE_ERROR is not set
      # CONFIG_ATA_FORCE is not set
      # CONFIG_ATA_ACPI is not set
      # CONFIG_SATA_PMP is not set
      # CONFIG_SATA_AHCI is not set
      # CONFIG_SCSI_PROC_FS is not set
      # CONFIG_SCSI_LOWLEVEL is not set
    '';
  };
  nix = import ./nix.nix { inherit pkgs compiler lto; };
  # Only the CA bundle file from cacert, for curl's TLS (nix.conf ssl-cert-file).
  caBundle = pkgs.runCommand "ca-bundle" { } "install -Dm444 ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt $out/ca-bundle.crt";
  closure = pkgs.closureInfo { rootPaths = [ nix.cli caBundle ]; };
  busybox = "${import ./busybox.nix { inherit pkgs; extraApplets = lib.optional squashfs "FEATURE_MOUNT_LOOP"; }}/bin/busybox";
  init = pkgs.replaceVars ./source/initramfs-init { nix = nix.cli; inherit layout; };
  setup = pkgs.replaceVars ./source/nix-setup { nix = nix.cli; roots = "${nix.cli} ${caBundle}"; caBundle = "${caBundle}/ca-bundle.crt"; };
  probe = pkgs.replaceVars ./source/nix-probe { nix = nix.cli; };
  syslinux = "${pkgs.syslinux}/share/syslinux";

  # The ISO's files: kernel, initrd, the two ISOLINUX files it cannot boot without, and in the
  # squashfs layout the store image. Split from the xorriso step so the option matrix reuses it.
  tree = pkgs.runCommand "iso-tiny-tree-${layout}" {
    nativeBuildInputs = with pkgs; [ python3 cpio xz squashfsTools ];
  } (''
    mkdir -p $out early/{dev,proc,sys,new,bin,run}
    store=${if squashfs then "store" else "early/nix/store"}
    mkdir -p $store
    cp -a ${nix.cli} ${caBundle} $store/
    python3 ${./source/register.py} $store ${closure}/registration early/run/nix-registration

    cp ${busybox} early/bin/busybox
    for name in cat chmod cp mkdir mount sleep switch_root; do ln -s busybox "early/bin/$name"; done
    install -m755 ${init} early/init
    install -m755 ${./source/console} early/console
    install -m644 ${setup} early/run/nix-setup
    install -m644 ${probe} early/run/nix-probe
    install -m644 ${./source/nix-demo.nix} early/run/nix-demo.nix
    install -m755 ${./source/udhcpc.script} early/run/udhcpc.script
    (cd early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) >initrd.cpio
  '' + (if squashfs then ''
    xz -T1 -9e --lzma2=dict=1MiB --check=crc32 <initrd.cpio >$out/initrd.xz
    mksquashfs store $out/store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
  '' else ''
    # One xz stream over the whole root, BCJ-filtered for the Nix binary, with a dictionary that
    # covers the entire cpio (~10.5 MB). The kernel's unxz allocates the dictionary at boot only.
    test "$(stat -c %s initrd.cpio)" -le $((12 * 1024 * 1024))
    xz -T1 --x86 --lzma2=preset=9e,dict=12MiB --check=crc32 <initrd.cpio >$out/initrd.xz
  '') + ''
    cp ${kernel}/bzImage $out/linux
    cp ${syslinux}/isolinux.bin ${syslinux}/ldlinux.c32 $out/
    printf 'serial 0 115200\nprompt 0\ndefault tiny\nlabel tiny\n  kernel /linux\n  append initrd=/initrd.xz %s\n' \
      "$(cat ${./cmdline})" >$out/isolinux.cfg
  '');

  # -boot-info-table patches isolinux.bin with its own LBA; -isohybrid-mbr adds the MBR that lets
  # the same file boot as a disk. -partition_cyl_align must follow -isohybrid-mbr, which resets it.
  mkIso = { joliet, pad, cylAlign, passthru ? { } }: pkgs.runCommand "iso-tiny-${layout}${lib.optionalString joliet "-joliet"}${lib.optionalString pad "-pad"}${lib.optionalString cylAlign "-cyl"}.iso" {
    nativeBuildInputs = [ pkgs.xorriso ];
    inherit passthru;
  } ''
    xorriso -as mkisofs -o $out -V NIX_TINY -R ${lib.optionalString joliet "-J"} ${lib.optionalString (!pad) "-no-pad"} \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin ${lib.optionalString (!cylAlign) "-partition_cyl_align off"} ${tree}
  '';
  image = mkIso { inherit joliet pad cylAlign; passthru = { inherit kernel nix tree check matrix; }; };

  memory = "128";
  # Boots twice from -cdrom under QEMU (TCG): the base BusyBox probe, then the nix-daemon probe.
  # The base probe also boots the same file as a disk, to keep the isohybrid MBR honest.
  check = pkgs.runCommand "iso-tiny-${layout}-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${image} --memory ${memory} --layout ${layout} --boot cdrom | tee $out
    python3 ${./check-nix.py} ${image} --memory ${memory} --boot cdrom | tee -a $out
    python3 ${./check.py} ${image} --memory ${memory} --layout ${layout} --boot disk | tee -a $out
  '';

  # Every xorriso option combination over the same tree: bytes, and a base boot probe from -cdrom
  # for each, so a size win that breaks El Torito boot fails the build.
  combos = lib.cartesianProduct { joliet = [ false true ]; pad = [ false true ]; cylAlign = [ false true ]; };
  matrix = pkgs.runCommand "iso-tiny-${layout}-matrix" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } (''
    for f in ${tree}/*; do printf '%-14s %10d\n' "''${f##*/}" "$(stat -c %s "$f")"; done >$out
    printf 'tree (files)   %10d\n' "$(cat ${tree}/* | wc -c)" >>$out
  '' + lib.concatMapStrings (c: let iso = mkIso c; in ''
    python3 ${./check.py} ${iso} --memory ${memory} --layout ${layout} >/dev/null
    printf 'joliet=%-5s pad=%-5s cylAlign=%-5s %10d\n' ${lib.boolToString c.joliet} ${lib.boolToString c.pad} \
      ${lib.boolToString c.cylAlign} "$(stat -c %s ${iso})" >>$out
  '') combos);
in
image
