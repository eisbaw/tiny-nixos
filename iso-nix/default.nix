# iso-slim (systemd-slim's store, NixOS activation and systemd PID 1 as a hybrid ISO that boots
# from QEMU -cdrom) plus nix-tiny's static LTO musl Nix as a multi-user, sandboxed nix-daemon
# over a tmpfs overlay of the projected store.
#
# Only iso-slim's default layout is built: the squashfs store is MBR partition 2 appended after
# the ISO9660 session, with no xorriso tail pad and no cylinder alignment. iso-slim measures the
# alternatives; they do not interact with Nix.
{ pkgs ? import (import ./pin.nix) { } }:
let
  top = (import ./experiment.nix { inherit pkgs; }).toplevel;
  plugins = import ./plugins.nix { inherit pkgs; };
  busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
  syslinux = "${pkgs.syslinux}/share/syslinux";
  # nix-tiny's nix.nix, byte for byte: a single stripped static binary with no store references,
  # so its closure is itself and it needs no libraries from the NixOS store.
  nix = import ./nix.nix { inherit pkgs; };
  roots = [ top nix.cli ];
  closure = pkgs.closureInfo { rootPaths = roots; };
  setup = pkgs.replaceVars ./source/nix-setup { nix = nix.cli; };
  probe = pkgs.replaceVars ./source/nix-probe { nix = nix.cli; };
  init = pkgs.replaceVars ./early-init { nix = nix.cli; };

  # Same kernel as iso-slim (appended layout): systemd-slim's kernel.config plus the PIIX ATAPI
  # CD-ROM path. systemd-slim's config already has overlayfs and the namespaces the sandbox uses.
  cdromConfig = [
    "CONFIG_SCSI=y" "CONFIG_BLK_DEV_SR=y"
    "CONFIG_ATA=y" "CONFIG_ATA_SFF=y" "CONFIG_ATA_BMDMA=y" "CONFIG_ATA_PIIX=y"
    "# CONFIG_SCSI_PROC_FS is not set" "# CONFIG_BLK_DEV_BSG is not set"
    "# CONFIG_SCSI_LOWLEVEL is not set" "# CONFIG_ATA_VERBOSE_ERROR is not set"
    "# CONFIG_ATA_FORCE is not set" "# CONFIG_ATA_ACPI is not set" "# CONFIG_SATA_PMP is not set"
  ];
  kernel = import ./kernel.nix { inherit pkgs; extraConfig = cdromConfig; };

  iso = pkgs.runCommand "iso-nix.iso" {
    nativeBuildInputs = with pkgs; [ python3 binutils cpio xz squashfsTools xorriso ];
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
    cp -a ${nix.cli} out/store/
    # NAR hashes of the projected (pruned, stripped) contents, so --verify --check-contents holds.
    python3 ${./source/register.py} out/store ${closure}/registration out/nix-registration

    mkdir -p out/cd out/early/{dev,proc,sys,new,bin}
    cp ${kernel}/bzImage out/cd/linux
    cp ${busybox} out/early/bin/busybox
    for name in mount mkdir cat chmod switch_root sleep od losetup; do ln -s busybox "out/early/bin/$name"; done
    install -m755 ${init} out/early/init
    install -m644 out/nix-registration out/early/nix-registration
    install -m644 ${setup} out/early/nix-setup
    install -m644 ${probe} out/early/nix-probe
    install -m644 ${./source/nix-demo.nix} out/early/nix-demo.nix
    (cd out/early && find . -print0 | sort -z | cpio --null -o -H newc --owner=0:0 --reproducible) \
      | xz -T1 -9e --check=crc32 >out/cd/initrd.xz
    mksquashfs out/store out/store.sqfs -noappend -all-root -comp xz -b 1M -Xbcj x86 -no-progress
    cp ${syslinux}/{isolinux.bin,ldlinux.c32} out/cd/
    cp ${./isolinux.cfg} out/cd/isolinux.cfg
    # -partition_cyl_align off must come after -isohybrid-mbr, which re-enables alignment.
    xorriso -as mkisofs -o $out -no-pad -V NIXOS_TINY -R \
      -b isolinux.bin -c boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table \
      -isohybrid-mbr ${syslinux}/isohdpfx.bin -partition_cyl_align off \
      -append_partition 2 0x83 out/store.sqfs out/cd 2>xorriso.log \
      || { cat xorriso.log >&2; exit 1; }
    cat xorriso.log
    if grep -F 'Aligned image size to cylinder size' xorriso.log; then exit 1; fi
  '';

  # Boots the ISO twice from -cdrom -boot d under QEMU (TCG, 256 MiB): the base systemd-slim
  # login probe, then the nix-daemon probe.
  check = pkgs.runCommand "iso-nix-check" {
    nativeBuildInputs = [ pkgs.qemu_test pkgs.python3 ];
  } ''
    python3 ${./check.py} ${iso} --memory 256 | tee $out
    python3 ${./check-nix.py} ${iso} --memory 256 | tee -a $out
  '';
in
iso
