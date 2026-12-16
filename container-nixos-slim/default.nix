# A minimal NixOS 26.05 userspace as a single-layer OCI/Docker image: configuration.nix's
# perlless container system (no kernel, initrd, bootloader, e2fsprogs, kmod or hwdb),
# pre-activated, with a registered store and a login shell as the entrypoint.
# --arg musl true: the same system with musl as the target libc (musl.nix, from nixos-real).
{ pkgs ? import (import ./pin.nix) { }, musl ? false }:
let
  inherit (pkgs) lib runCommand;
  nixos = if musl then import "${pkgs.path}/nixos/lib/eval-config.nix" {
    modules = [ ./configuration.nix ./musl.nix ];
  } else pkgs.nixos { imports = [ ./configuration.nix ]; };
  inherit (nixos) config;
  toplevel = config.system.build.toplevel;
  closure = pkgs.closureInfo { rootPaths = [ toplevel ]; };
  name = "container-nixos-slim" + lib.optionalString musl "-musl";
  refName = "localhost/${name}:latest";

  mkrootfs = pkgs.replaceVars ./source/mkrootfs {
    inherit toplevel closure;
    inherit (config.environment) binsh usrbinenv;
    nix = config.nix.package;
    sqlite = lib.getBin pkgs.sqlite;
    setupEtc = "${./source/setup-etc.py}";
  };
  # The OCI image config minus `rootfs`, which source/oci.py derives from the layer. PATH is
  # NixOS's system profile; the login shell (Cmd) adds the rest of the NixOS environment
  # through /etc/profile, as on a booted system.
  shell = "/run/current-system/sw/bin/bash";
  imageConfig = {
    architecture = "amd64";
    os = "linux";
    created = "1970-01-01T00:00:00Z";
    config = {
      # USER: set-environment builds per-user profile paths from it; runtimes set only HOME.
      Env = [ "PATH=/run/current-system/sw/bin" "USER=root" ];
      Cmd = [ shell "--login" ];
      WorkingDir = "/root";
    };
  };

  # The rootfs is built and archived in one derivation: as a store path of its own, Nix would
  # canonicalize its modes (/tmp 1777, /root 700, /etc/shadow 000).
  # oci.py runs as root of a user namespace to read the mode-000 /etc/shadow it owns.
  tar = runCommand "${name}.tar" { nativeBuildInputs = [ pkgs.python3 pkgs.util-linux ]; } ''
    mkdir rootfs
    bash ${mkrootfs} rootfs
    unshare -Ur python3 ${./source/oci.py} rootfs ${pkgs.writeText "config.json" (builtins.toJSON imageConfig)} ${refName} $out
  '';
  gzip = src: name: runCommand name { } "gzip -9 -n <${src} >$out";
  xz = src: name: runCommand name { nativeBuildInputs = [ pkgs.xz ]; } "xz -9e -T1 <${src} >$out";
  image = gzip tar "${name}.tar.gz";
  imageXz = xz tar "${name}.tar.xz";

  # Exact byte counts. closure-nar: what `nix path-info -S` reports for the system (the
  # metric of nixos-real's 223,826,800 bytes); layer-file-bytes: regular-file contents of the
  # rootfs (hard links once); layer-tar: the uncompressed layer blob.
  sizes = runCommand "${name}-sizes" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    row() { printf '%-18s %10d\n' "$1" "$2" >>$out; }
    row closure-nar "$(cat ${closure}/total-nar-size)"
    row closure-paths "$(wc -l <${closure}/store-paths)"
    python3 ${./source/layer-size.py} ${tar} | while read -r key value; do row "$key" "$value"; done
    row image.tar "$(stat -L -c %s ${tar})"
    row image.tar.gz "$(stat -L -c %s ${image})"
    row image.tar.xz "$(stat -L -c %s ${imageXz})"
  '';

  # Format validation of both compressed archives, then the extracted rootfs runs the probe
  # as root in a user+mount+pid namespace, entered with pivot_root like runc does.
  check = runCommand "${name}-check" {
    nativeBuildInputs = [ pkgs.python3 pkgs.util-linux ];
  } ''
    set -o pipefail
    python3 ${./check-oci.py} ${imageXz} layer-xz.tar ${toplevel} ${closure}/store-paths | tee $out
    python3 ${./check-oci.py} ${image} layer.tar ${toplevel} ${closure}/store-paths | tee -a $out
    cmp layer.tar layer-xz.tar
    mkdir root
    unshare -Ur tar -C root -xpf layer.tar
    mkdir root/proc root/dev
    # The old root is detached with a static BusyBox: a dynamic umount can't find its loader
    # once / has moved. env -i: the probe must get its environment from the image alone.
    # build-users-group: as root, Nix chowns the store to the nixbld group, a gid that this
    # single-id user namespace does not map (rootless podman maps it; podman-check keeps it).
    unshare -Urmpf --kill-child sh -c '
      set -eu
      mount --bind root root
      mount -t proc proc root/proc
      mount --rbind /dev root/dev
      mkdir root/.old-root
      cd root
      pivot_root . .old-root
      /.old-root${pkgs.pkgsStatic.busybox}/bin/busybox umount -l /.old-root
      /run/current-system/sw/bin/rmdir /.old-root
      exec /usr/bin/env -i PATH=/run/current-system/sw/bin HOME=/root USER=root \
        PROBE_TOPLEVEL=${toplevel} PROBE_LIBC=${if musl then "musl" else "glibc"} \
        "NIX_CONFIG=build-users-group =" \
        ${shell} --login -s
    ' <${./source/probe} 2>&1 | tee -a $out
    for marker in OCI_FORMAT_OK CONTAINER_OK; do
      grep -q "^$marker" $out || { echo "missing $marker" >&2; exit 1; }
    done
  '';
in
image.overrideAttrs {
  passthru = { inherit nixos toplevel closure tar imageXz sizes check mkrootfs; };
}
