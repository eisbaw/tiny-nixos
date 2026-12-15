# systemd-slim's kernel, projected store, NixOS activation and systemd PID 1 as a hybrid
# El Torito ISO that boots from QEMU -cdrom (an ATAPI drive on the PIIX IDE controller).
#
# layout: where the squashfs store lives on the CD (both are measured in README.md):
#   "appended" - xorriso -append_partition 2 after the ISO9660 session; stage 1 loop-mounts
#                /dev/sr0 at the partition's MBR offset, so the kernel needs no ISO9660 reader.
#   "embedded" - /store.sqfs as a file inside the ISO9660 session; stage 1 mounts the CD.
# pad: false strips xorriso's 300 KiB tail pad (-no-pad) and the isohybrid 1 MiB cylinder
#   alignment (-partition_cyl_align off); true keeps xorriso's defaults, to measure them.
{ pkgs ? import (import ./pin.nix) { }, layout ? "appended", pad ? false }:
assert pkgs.lib.assertOneOf "layout" layout [ "appended" "embedded" ];
let
  top = (import ./experiment.nix { inherit pkgs; }).toplevel;
  plugins = import ./plugins.nix { inherit pkgs; };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";

  # kernel.config is systemd-slim's, byte for byte; this is the whole -cdrom delta. QEMU's
  # default i440fx machine exposes -cdrom as an ATAPI device on the PIIX3 IDE controller:
  # ata_piix (needs ATA_SFF + ATA_BMDMA) -> libata -> SCSI midlayer -> sr (/dev/sr0).
  # The disabled lines are olddefconfig defaults that a PIIX ATAPI drive does not use; they
  # cost 8,192 bytes of bzImage when left on.
  cdromConfig = [
    "CONFIG_SCSI=y" "CONFIG_BLK_DEV_SR=y"
    "CONFIG_ATA=y" "CONFIG_ATA_SFF=y" "CONFIG_ATA_BMDMA=y" "CONFIG_ATA_PIIX=y"
    "# CONFIG_SCSI_PROC_FS is not set" "# CONFIG_BLK_DEV_BSG is not set"
    "# CONFIG_SCSI_LOWLEVEL is not set" "# CONFIG_ATA_VERBOSE_ERROR is not set"
    "# CONFIG_ATA_FORCE is not set" "# CONFIG_ATA_ACPI is not set" "# CONFIG_SATA_PMP is not set"
  ];
  # Rock Ridge needs no option; xorriso writes no Joliet tree and nothing is zisofs-compressed.
  layoutConfig = {
    appended = [ ];
    embedded = [ "CONFIG_ISO9660_FS=y" "# CONFIG_JOLIET is not set" "# CONFIG_ZISOFS is not set" ];
  }.${layout};
  kernel = import ./kernel.nix { inherit pkgs; extraConfig = cdromConfig ++ layoutConfig; };

  storePlacement = {
    appended = "-append_partition 2 0x83 out/store.sqfs";
    embedded = "-graft-points /store.sqfs=out/store.sqfs";
  }.${layout};
  # -partition_cyl_align must come after -isohybrid-mbr: in xorriso's mkisofs emulation
  # -isohybrid-mbr re-enables cylinder alignment, silently undoing an earlier "off" (which is
  # what systemd-slim's command line does; its image still carries up to 1 MiB of alignment).
  noPad = if pad then "" else "-no-pad";
  noAlign = if pad then "" else "-partition_cyl_align off";

  iso = pkgs.runCommand "iso-slim-${layout}${if pad then "-pad" else ""}.iso" {
    nativeBuildInputs = with pkgs; [ python3 binutils cpio xz squashfsTools xorriso ];
    passthru = { inherit kernel plugins top check; };
  } (''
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
    for name in mount mkdir cat chmod switch_root sleep od losetup; do ln -s busybox "out/early/bin/$name"; done
    sed 's/@layout@/${layout}/' ${./early-init} >out/early/init
    chmod 755 out/early/init
    (cd out/early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --check=crc32 >out/cd/initrd.xz
    mksquashfs out/store out/store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} out/cd/
    cp ${./isolinux.cfg} out/cd/isolinux.cfg
    xorriso -as mkisofs -o $out ${noPad} -V NIXOS_TINY -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin ${noAlign} ${storePlacement} out/cd 2>xorriso.log \
      || { cat xorriso.log >&2; exit 1; }
    cat xorriso.log
  '' + pkgs.lib.optionalString (!pad) ''
    # Fail if libisofs aligned anyway (the option-order trap above, or a future default).
    if grep -F 'Aligned image size to cylinder size' xorriso.log; then exit 1; fi
  '');

  # Boots the ISO from -cdrom under QEMU (TCG) and runs the serial-console login probe.
  check = pkgs.runCommand "iso-slim-${layout}-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${iso} --layout ${layout} | tee $out
  '';
in
iso
